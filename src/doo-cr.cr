# Copyright (C) 2026 Devin Shwagginz
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.
#
# ==> The entry point for Doo-cr

MAIN_THREAD = Thread.current

class Fiber::ExecutionContext::Monitor
  private def transfer_schedulers_blocked_on_syscall : Nil
    ExecutionContext.each do |execution_context|
      execution_context.each_scheduler do |scheduler|
        next if scheduler.thread == MAIN_THREAD # must come before detach_syscall?, which consumes the flag
        next unless scheduler.detach_syscall?

        @busy = true
        pool = ExecutionContext.thread_pool
        pool.detach(scheduler.thread)
        pool.checkout(scheduler)
      end
    end
  end
end

Fiber::ExecutionContext.default.resize(1)

# A Fiber SpinLock mainly so that the audio fiber doesn't jump off its thread
struct SpinLock
  def initialize
    @flag = Atomic(Bool).new(false)
  end

  def synchronize(&)
    until @flag.compare_and_set(false, true)[1]
      LibC.sched_yield # let another OS thread run; does NOT touch Crystal's fiber scheduler
    end
    begin
      yield
    ensure
      @flag.set(false)
    end
  end
end

lib LibC
  fun sched_yield : Int32
end

require "socket"
require "digest/sha256"

require "./doo-cr/lib_doocr.cr"
require "./doo-cr/lib.cr"
require "./doo-cr/**"

require "raylib-cr"
require "raylib-cr/audio.cr"
require "./adlmidi.cr"
require "./crymble.cr"

# The Doocr module housing all code
#
# TODO: Add mod examples into readme
# TODO: Add infinite comments to everything ever
# TODO: Fix Linux (Ubuntu) audio bugging
# TODO: Optimize drawing code
# TODO: Fix game jitter on lower end hardware (less cpu cores)
# TODO: Figure out why the game doesn't display on windows on older gpus
# TODO: Add lobby system
# TODO: Add custom player names
# TODO: Add better crash/error handling (possible error gui)
# TODO: Gui exit for timedemos or demos in general (stats page)
module Doocr
  VERSION_STR = "2.0" # Used for displaying
  # Demo compatible version (Gameplay version)
  DEMOVERSION = 110
  # Save compatible version (Save data version)
  SAVEVERSION = 11
  # Net compatible version (Netcode version)
  NETVERSION = 16

  BUILD_TIME = {{ "#{`date -u +"%m-%d-%Y %H:%M:%S UTC"`.strip}" }}

  # The resolution of the player's viewport for hardware rendering
  # NOTE: the screen wipe is only designed for 320 x 240
  #        the game will snap from 320 x 240 to whatever res is set here after wiping
  @@sres_x = 320
  @@sres_y = 240

  class_property should_boot : Bool = false

  # Launch gui if needed
  if ARGV.includes?("-nolaunch")
    @@should_boot = true
  else
    CrymbleUI.run(Doocr::LaunchApp.new)
    exit unless @@should_boot
  end

  # Create seperate thread so audio updates seperately from game code
  unless ARGV.includes?("-headless") || ARGV.includes?("-nosound")
    audio_context = Fiber::ExecutionContext::Isolated.new("doom-audio") do
      Doocr.update_audio
    end
  end

  @@pause_socket = false
  # Create a seperate thread for the packets-in buffer during a netgame
  if ARGV.includes?("-net")
    net_context = Fiber::ExecutionContext::Isolated.new("doom-net") do
      until @@insocket
      end
      sock = @@insocket.not_nil!
      loop do
        next if @@pause_socket
        sw_ptr = GC.malloc(sizeof(CDoom::Doomdata)).as(CDoom::Doomdata*)
        buf = Bytes.new(sw_ptr.as(UInt8*), sizeof(CDoom::Doomdata))
        begin
          c, fromaddress = sock.receive(buf)
          @@recv_channel.send({sw_ptr.value, c, fromaddress})
        rescue ex
        end
      end
    end
  end

  alias IOJob = {String, String, Bytes?, ::Channel({Bytes, Bool})} # path, mode, write_data (nil=read), response
  @@io_jobs = ::Channel(IOJob).new

  MIDI_TIMOUT = 100.millisecond

  enum MIDIJobs
    Play
    Stop
    ChangeBank
    SetPanEnabled
  end

  alias MIDIJob = {MIDIJobs, UInt8*, Int32} # Mode, Song data, misc
  @@midi_jobs = ::Channel(MIDIJob).new

  # Create a thread for File IO
  io_context = Fiber::ExecutionContext::Isolated.new("doom-io") do
    loop do
      path, mode, write_data, response = @@io_jobs.receive
      if data = write_data
        begin
          File.write(path, data)
          response.send({Bytes.empty, true})
        rescue
          response.send({Bytes.empty, false})
        end
      else
        begin
          response.send({File.read(path).to_slice, true})
        rescue
          response.send({Bytes.empty, false})
        end
      end
    end
  end
end

# Wait until audio is ready if needed
until (ARGV.includes?("-headless") || ARGV.includes?("-nosound")) || (RAudio.audio_device_ready? && Doocr.adlmidi_initialized)
end

Doocr.make_mod do |mod|
  mod.add_weapon Doocr::Mod::Weapon::WeaponSlot::Pistol do |weapon|
    weapon.ammo_type = Doocr::Mod::Weapon::AmmoType::Clip
    weapon.states do |up, down, ready, atk, flash|
      ready.add "PISG", 'A', 1, (->CDoom.a_weapon_ready).pointer
      ready.loop

      down.add "PISG", 'A', 1, (->CDoom.a_lower).pointer
      down.loop

      up.add "PISG", 'A', 1, (->CDoom.a_raise).pointer
      up.loop

      atk.add "PISG", 'A', 4
      atk.add "PISG", 'B', 6 do
        player = mod.get_player
        unless player.value.mo.null?
          mo = player.value.mo

          mo.value.momz = Doocr::FRACUNIT * 20
        end
      end
      atk.add "PISG", 'C', 4
      atk.add "PISG", 'B', 5, (->CDoom.a_refire).pointer
      atk.goto ready

      flash.add_lit "PISF", 'A', 7, (->CDoom.a_light1).pointer
      flash.goto 1
    end
  end
end

# Make it happen!
Doocr.doom_init
