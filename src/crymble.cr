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
# ==> The frontend GUI boot launcher

require "crymble-ui"
require "ini"
require "json"

lib LibCSFMLClipboard
  fun sfClipboard_setString(text : LibC::Char*)
end

module CrymbleUI
  def self.run(app : CrymbleUI::App)
    {% if flag?(:darwin) %}
      # Cocoa/AppKit (windows, menus) must be created on the process's main thread
      run_gui(app)
    {% elsif Fiber.has_constant?("ExecutionContext") %}
      Fiber::ExecutionContext::Isolated.new("crymbleui-gui") { run_gui(app) }.wait
    {% else %}
      run_gui(app)
    {% end %}
  end
end

module Doocr
  class LaunchApp < CrymbleUI::App
    CONFIGFILE = "gui.ini"
    WADSFILE   = "wads.json"
    LOGO       = embed_image("./logo/doo-cr.png")

    STARTTEXT   = "Launch"
    CONNECTTEXT = "Connect to ip"

    HOSTTEXT     = "Host with parms"
    HOSTDEMOTEXT = "Host and record with parms"

    state start_text : String = STARTTEXT
    state host_text : String = HOSTTEXT

    state warp_mapepi : String = ""
    state warp_level : String = ""
    SKILLS = ["I'm Too Young To Die", "Hey, Not Too Rough", "Hurt Me Plenty", "Ultra-Violence", "Nightmare!"]
    state skill : Int32 = 3
    state nomonsters : Bool = false
    state respawn : Bool = false
    state fastmonsters : Bool = false

    NETMODES = ["Co-op", "Deathmatch", "AltDeath"]
    state netmode : Int32 = 0
    state connectip : String = ""
    state port : String = ""
    state timer : String = ""
    state dup : String = ""
    state extratic : String = ""

    state iwad : String = ""
    state fwad : Bool = false
    state merge : String = ""
    state merges : Array(String) = [] of String
    state patch : String = ""
    state patches : Array(String) = [] of String

    state demo : String = ""
    state nodraw : Bool = false
    state noblit : Bool = false
    state maxdemo : String = ""

    state loadgame : String = ""
    state config : String = ""
    state headless : Bool = false
    state nosound : Bool = false
    state devparm : Bool = false
    state turbo : String = ""
    state mem : String = ""
    state nospectre : Bool = false
    state blockmap : Bool = false

    state bpioaddress : String = ""
    state bpioport : String = ""

    def play
      save_files

      if Socket::IPAddress.valid?(self.connectip) && !ARGV.includes?("-playdemo") && !ARGV.includes?("-timedemo")
        ARGV.concat(["-net", self.connectip])
      end

      ARGV.concat(["-port", port]) unless port.empty?
      ARGV << "-deathmatch" if netmode == 1
      ARGV << "-altdeath" if netmode == 2
      ARGV.concat(["-timer", timer]) unless timer.empty?
      ARGV.concat(["-dup", dup]) unless dup.empty?
      ARGV.concat(["-extratic", extratic]) unless extratic.empty?

      ARGV.concat(["-warp", warp_mapepi]) unless warp_mapepi.empty?
      ARGV << warp_level unless warp_mapepi.empty? || warp_level.empty?
      ARGV.concat(["-skill", skill.to_s]) unless warp_mapepi.empty?
      ARGV << "-nomonsters" if nomonsters
      ARGV << "-respawn" if respawn
      ARGV << "-fast" if fastmonsters

      if fwad
        ARGV.concat(["-fwad", iwad]) unless iwad.empty?
      else
        ARGV.concat(["-iwad", iwad]) unless iwad.empty?
      end

      unless merges.empty?
        ARGV << "-merge"
        ARGV.concat(merges)
        ARGV << merge unless merge.empty?
      end

      unless patches.empty?
        ARGV << "-file"
        ARGV.concat(patches)
        ARGV << patch unless patch.empty?
      end

      ARGV << "-nodraw" if nodraw
      ARGV << "-noblit" if noblit
      ARGV.concat(["-maxdemo", maxdemo]) unless maxdemo.empty?

      ARGV.concat(["-loadgame", "#{loadgame.to_i - 1}"]) unless loadgame.empty?
      ARGV.concat(["-config", config]) unless config.empty?
      ARGV << "-headless" if headless
      ARGV << "-nosound" if nosound
      ARGV << "-devparm" if devparm
      ARGV.concat(["-turbo", turbo]) unless turbo.empty?
      ARGV.concat(["-mem", mem]) unless mem.empty?
      ARGV << "-nospectre" if nospectre
      ARGV << "-blockmap" if blockmap

      ARGV.concat(["-initfaceip", bpioaddress]) unless bpioaddress.empty?
      ARGV.concat(["-initfaceport", bpioport]) unless bpioport.empty?

      Doocr.should_boot = true
      quit
    end

    # Read in the launcher's configuration
    def read_files
      if File.exists?(WADSFILE)
        json = Array(Array(String)).from_json(File.read(WADSFILE))
        self.merges.concat(json[0])
        self.patches.concat(json[1])
      end

      if File.exists?(CONFIGFILE)
        ini = INI.parse(File.read(CONFIGFILE))["gui"]
        ini["warp_mapepi"]?.try { |i| self.warp_mapepi = i }
        ini["warp_level"]?.try { |i| self.warp_level = i }
        ini["skill"]?.try { |i| self.skill = i.to_i32 }
        ini["nomonsters"]?.try { |i| self.nomonsters = i == "true" }
        ini["respawn"]?.try { |i| self.respawn = i == "true" }
        ini["fastmonsters"]?.try { |i| self.fastmonsters = i == "true" }

        ini["netmode"]?.try { |i| self.netmode = i.to_i32 }
        ini["connectip"]?.try { |i| self.connectip = i }
        self.start_text = self.connectip.empty? ? STARTTEXT : CONNECTTEXT
        ini["port"]?.try { |i| self.port = i }
        ini["timer"]?.try { |i| self.timer = i }
        ini["dup"]?.try { |i| self.dup = i }
        ini["extratic"]?.try { |i| self.extratic = i }

        ini["iwad"]?.try { |i| self.iwad = i }
        ini["fwad"]?.try { |i| self.fwad = i == "true" }
        ini["patch"]?.try { |i| self.patch = i }
        ini["merge"]?.try { |i| self.merge = i }

        ini["demo"]?.try { |i| self.demo = i }
        self.host_text = self.demo.empty? ? HOSTTEXT : HOSTDEMOTEXT
        ini["nodraw"]?.try { |i| self.nodraw = i == "true" }
        ini["noblit"]?.try { |i| self.noblit = i == "true" }
        ini["maxdemo"]?.try { |i| self.maxdemo = i }

        ini["loadgame"]?.try { |i| self.loadgame = i }
        ini["config"]?.try { |i| self.config = i }
        ini["headless"]?.try { |i| self.headless = i == "true" }
        ini["nosound"]?.try { |i| self.nosound = i == "true" }
        ini["devparm"]?.try { |i| self.devparm = i == "true" }
        ini["turbo"]?.try { |i| self.turbo = i }
        ini["mem"]?.try { |i| self.mem = i }
        ini["nospectre"]?.try { |i| self.nospectre = i == "true" }
        ini["blockmap"]?.try { |i| self.blockmap = i == "true" }

        ini["initfaceip"]?.try { |i| self.bpioaddress = i }
        ini["initfaceport"]?.try { |i| self.bpioport = i }
      end
    end

    # Saves the launcher's configuration
    def save_files
      File.write(WADSFILE, [merges, patches].to_json)
      ini = {
        "gui" => {
          "warp_mapepi"  => self.warp_mapepi,
          "warp_level"   => self.warp_level,
          "skill"        => self.skill.to_s,
          "nomonsters"   => self.nomonsters ? "true" : "false",
          "respawn"      => self.respawn ? "true" : "false",
          "fastmonsters" => self.fastmonsters ? "true" : "false",

          "netmode"   => self.netmode.to_s,
          "connectip" => self.connectip,
          "port"      => self.port,
          "timer"     => self.timer,
          "dup"       => self.dup,
          "extratic"  => self.extratic,

          "iwad"  => self.iwad,
          "fwad"  => self.fwad ? "true" : "false",
          "patch" => self.patch,
          "merge" => self.merge,

          "demo"    => self.demo,
          "nodraw"  => self.nodraw ? "true" : "false",
          "noblit"  => self.noblit ? "true" : "false",
          "maxdemo" => self.maxdemo,

          "loadgame"  => self.loadgame,
          "config"    => self.config,
          "headless"  => self.headless ? "true" : "false",
          "nosound"   => self.nosound ? "true" : "false",
          "devparm"   => self.devparm ? "true" : "false",
          "turbo"     => self.turbo,
          "mem"       => self.mem,
          "nospectre" => self.nospectre ? "true" : "false",
          "blockmap"  => self.blockmap ? "true" : "false",

          "initfaceip"   => self.bpioaddress,
          "initfaceport" => self.bpioport,

        },
      }

      File.write(CONFIGFILE, INI.build(ini))
    end

    @loaded = false

    def build : CrymbleUI::Widget
      unless @loaded
        @loaded = true
        read_files
      end

      window("DOO-CR Launcher", 540, 665) do
        vstack do
          image(LOGO, width: 540.0, height: 540.0/2.99576271)
          expanded do
            tabs do
              tab("Wad") do
                expanded do
                  vstack do
                    text("IWAD")
                    text_input(value: iwad, placeholder: "default") do |value|
                      self.iwad = value
                    end
                    checkbox("Force WAD", fwad)
                    expanded do
                      hstack do
                        expanded do
                          vstack do
                            text("Patch")
                            text_input(value: patch, on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                              self.patch = value
                              if event.submit?
                                self.patches << self.patch
                                self.patch = ""
                              end
                            })
                            expanded do
                              scroll_view do
                                vstack do
                                  patches.each do |patch|
                                    button(patch, id: "btn_#{patch}") do
                                      self.patches = patches.reject { |btn| btn == patch }
                                    end
                                  end
                                end
                              end
                            end
                          end
                        end
                        expanded do
                          vstack do
                            text("Merge")
                            text_input(value: merge, on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                              self.merge = value
                              if event.submit?
                                self.merges << self.merge
                                self.merge = ""
                              end
                            })
                            expanded do
                              scroll_view do
                                vstack do
                                  merges.each do |merge|
                                    button(merge, id: "btn_#{merge}") do
                                      self.merges = merges.reject { |btn| btn == merge }
                                    end
                                  end
                                end
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end

              tab("Parameters") do
                expanded do
                  hstack do
                    expanded do
                      vstack do
                        text("Warp")
                        expanded do
                          scroll_view do
                            vstack do
                              text("Map / Episode")
                              text_input(value: warp_mapepi, placeholder: "1-32 / 1-4",
                                on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                                  if value.to_i?
                                    self.warp_mapepi = value
                                  else
                                    self.warp_mapepi = value.rchop
                                  end

                                  if event.submit?
                                    unless value.empty?
                                      self.warp_mapepi = value.to_i.clamp(1, (self.warp_level.empty? ? 32 : 4)).to_s
                                    end
                                  end
                                })
                              text("Level")
                              text_input(value: warp_level, placeholder: "1-9",
                                on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                                  if value.to_i?
                                    self.warp_level = value
                                  else
                                    self.warp_level = value.rchop
                                  end

                                  if event.submit?
                                    unless value.empty?
                                      self.warp_level = value.to_i.clamp(1, 9).to_s
                                      self.warp_mapepi = warp_mapepi.to_i.clamp(1, (self.warp_level.empty? ? 32 : 4)).to_s
                                    end
                                  end
                                })
                              text("Skill")
                              combo_box(items: SKILLS, selected: skill) do |index, value|
                                self.skill = index
                              end
                              checkbox("No Monsters", nomonsters)
                              checkbox("Respawning Monsters", respawn)
                              checkbox("Fast Monsters", fastmonsters)
                            end
                          end
                        end
                      end
                    end
                    expanded do
                      vstack do
                        text("Other")
                        expanded do
                          scroll_view do
                            vstack do
                              text("Loadgame #")
                              text_input(value: loadgame, placeholder: "1-6",
                                on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                                  if value.to_i?
                                    self.loadgame = value
                                  else
                                    self.loadgame = value.rchop
                                  end

                                  if event.submit?
                                    unless value.empty?
                                      self.loadgame = value.to_i.clamp(1, 6).to_s
                                    end
                                  end
                                })
                              text("Config")
                              text_input(value: config, placeholder: "config.cfg") do |value|
                                self.config = value
                              end
                              # checkbox("Headless", headless)
                              checkbox("No Sound", nosound)
                              checkbox("Devparm", devparm)
                              text("Turbo %")
                              text_input(value: turbo, placeholder: "10-400",
                                on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                                  if value.to_i?
                                    self.turbo = value
                                  else
                                    self.turbo = value.rchop
                                  end

                                  if event.submit?
                                    unless value.empty?
                                      self.turbo = value.to_i.clamp(10, 400).to_s
                                    end
                                  end
                                })
                              text("Memory MB")
                              text_input(value: mem, placeholder: "12") do |value|
                                if value.to_i?
                                  self.mem = value
                                else
                                  self.mem = value.rchop
                                end
                              end
                              checkbox("No Spectres", nospectre)
                              checkbox("Generate Blockmaps", blockmap)
                              text("Intiface IP")
                              text_input(value: bpioaddress, placeholder: "127.0.0.1") do |value|
                                self.bpioaddress = value
                              end
                              text("Intiface Port")
                              text_input(value: bpioport, placeholder: "12345") do |value|
                                if value.to_i?
                                  self.port = value
                                else
                                  self.port = value.rchop
                                end
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end

              tab("Net") do
                vstack do
                  expanded do
                    hstack do
                      text("Dup")
                      expanded do
                        text_input(value: dup, placeholder: "1-9",
                          on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                            if value.to_i?
                              self.dup = value
                            else
                              self.dup = value.rchop
                            end

                            if event.submit?
                              unless value.empty?
                                self.dup = value.to_i.clamp(1, 9).to_s
                              end
                            end
                          })
                      end
                      text("Extra Tic")
                      expanded do
                        text_input(value: extratic, placeholder: "1-4",
                          on_event: ->(value : String, event : CrymbleUI::TextInputEvent) {
                            if value.to_i?
                              self.extratic = value
                            else
                              self.extratic = value.rchop
                            end

                            if event.submit?
                              unless value.empty?
                                self.extratic = value.to_i.clamp(1, 4).to_s
                              end
                            end
                          })
                      end
                    end
                  end
                  expanded do
                    hstack do
                      text("Net Mode")
                      expanded do
                        combo_box(items: NETMODES, selected: netmode) do |index, value|
                          self.netmode = index
                        end
                      end
                      text("Timer MINS")
                      expanded do
                        text_input(value: timer, placeholder: "") do |value|
                          if value.to_i?
                            self.timer = value
                          else
                            self.timer = value.rchop
                          end
                        end
                      end
                    end
                  end
                  expanded do
                    hstack do
                      button(host_text) do
                        ARGV << "-net"
                        ARGV.concat(["-record", self.demo]) unless self.demo.empty? # Allow demo recording for net game
                        play
                      end
                      text("Port")
                      expanded do
                        text_input(value: port, placeholder: "5029") do |value|
                          if value.to_i?
                            self.port = value
                          else
                            self.port = value.rchop
                          end
                        end
                      end
                    end
                  end

                  expanded do
                    hstack do
                      expanded do
                        hstack do
                          text("Host IP")
                          expanded do
                            text_input(value: connectip, placeholder: "") do |value|
                              self.start_text = value.empty? ? STARTTEXT : CONNECTTEXT
                              self.connectip = value
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end

              tab("Demo") do
                vstack do
                  text("Demo Name/Path")
                  text_input(value: demo) do |value|
                    self.host_text = value.empty? ? HOSTTEXT : HOSTDEMOTEXT
                    self.demo = value
                  end
                  hstack do
                    vstack do
                      button("Play") do
                        ARGV.concat(["-playdemo", self.demo])
                        play
                      end
                      button("Record") do
                        ARGV.concat(["-record", self.demo])
                        play
                      end
                      button("Time") do
                        ARGV.concat(["-timedemo", self.demo])
                        play
                      end
                    end
                    vstack do
                      checkbox("No Draw", nodraw)
                      checkbox("No Blit", noblit)
                      text("Max Demo Size Kib")
                      text_input(value: maxdemo, placeholder: "none") do |value|
                        if value.to_i?
                          self.maxdemo = value
                        else
                          self.maxdemo = value.rchop
                        end
                      end
                    end
                  end
                end
              end

              tab("About") do
                text("DOO-CR v#{Doocr::VERSION_STR} - DEMO v#{Doocr::DEMOVERSION} | SAVE v#{Doocr::SAVEVERSION} | NET v#{Doocr::NETVERSION}\n" +
                     "Built #{BUILD_TIME}\n" +
                     "\n" +
                     "DOO-CR - Copyright (C) 2026 Devin Shwagginz\n" +
                     "This program comes with ABSOLUTELY NO WARRANTY\n" +
                     "This is free software, and you are welcome to redistribute it"
                )
              end
            end
          end
          hstack do
            expanded(flex: 1) { spacer }
            expanded(flex: 3) do
              button(start_text) do
                play
              end
            end

            expanded(flex: 1) do
              button("Quit") do
                save_files
                quit
              end
            end
            expanded(flex: 1) { spacer }
          end
        end
      end
    end
  end

  class CrashApp < CrymbleUI::App
    state log : String = ""

    def wrapped_text(text : String)
      text.split("\n").each do |chunk|
        flow(hspacing: 6.0, vspacing: 2.0) do
          chunk.split(" ").each { |word| text(word) }
        end
      end
    end

    def initialize(log : String)
      super()

      self.log = "DOO-CR encountered a fatal error!\n" +
                 "DOO-CR v#{Doocr::VERSION_STR} - #{BUILD_TIME} - DEMO v#{Doocr::DEMOVERSION} | SAVE v#{Doocr::SAVEVERSION} | NET v#{Doocr::NETVERSION}\n" +
                 "#{log}"
    end

    def build : CrymbleUI::Widget
      window("DOO-CR Crash Log", 700, 500) do
        button("Copy log to clipboard") do
          LibCSFMLClipboard.sfClipboard_setString(self.log)
        end
        expanded do
          scroll_view do
            wrapped_text(log)
          end
        end
      end
    end
  end
end
