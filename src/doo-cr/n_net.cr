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
# ==> Networking

module Doocr
  def self.net_buffer_size : Int32
    return offsetof(CDoom::Doomdata, @cmds) + sizeof(CDoom::Ticcmd) * Doocr.netbuffer.value.numtics
  end

  #
  # Checksum
  #
  def self.net_buffer_checksum : UInt32
    return 0_u32
  end

  def self.expand_tics(low : Int32) : Int32
    delta = low - (Doocr.maketic & 0xff)

    if delta >= -64 && delta <= 64
      return (Doocr.maketic & ~0xff) + low
    end
    if delta > 64
      return (Doocr.maketic & ~0xff) - 256 + low
    end
    if delta < -64
      return (Doocr.maketic & ~0xff) + 256 + low
    end

    CDoom.i_error("Error: expand_tics: strange value #{low} at maketic #{Doocr.maketic}")
    return 0
  end

  def self.h_send_packet(node : Int32, flags : Int32)
    Doocr.netbuffer.value.checksum = CDoom.net_buffer_checksum | flags.to_u32!

    if node == 0
      Doocr.netbuffer.copy_to(Doocr.reboundstore.to_unsafe, 1)
      Doocr.reboundpacket = 1
      return
    end

    return if Doocr.demoplayback != 0

    CDoom.i_error("Error: Tried to transmit to another node") if Doocr.netgame == 0

    Doocr.doomcom.value.command = CDoom::Command::SEND
    Doocr.doomcom.value.remotenode = node
    Doocr.doomcom.value.datalength = CDoom.net_buffer_size

    if Doocr.debugfile
      realretrans = -1
      if Doocr.netbuffer.value.checksum & NCMD_RETRANSMIT != 0
        realretrans = CDoom.expand_tics(Doocr.netbuffer.value.retransmitfrom)
      end

      Doocr.debug_fprint("send (")
      Doocr.debug_fprint(CDoom.doom_itoa(CDoom.expand_tics(Doocr.netbuffer.value.starttic), 10))
      Doocr.debug_fprint(" + ")
      Doocr.debug_fprint(CDoom.doom_itoa(Doocr.netbuffer.value.numtics, 10))
      Doocr.debug_fprint(", R ")
      Doocr.debug_fprint(CDoom.doom_itoa(realretrans, 10))
      Doocr.debug_fprint(") [")
      Doocr.debug_fprint(CDoom.doom_itoa(Doocr.doomcom.value.datalength, 10))
      Doocr.debug_fprint("] ")

      Doocr.doomcom.value.datalength.times do |i|
        Doocr.debug_fprint(CDoom.doom_itoa(Doocr.netbuffer.as(UInt8*)[i], 10))
        Doocr.debug_fprint(" ")
      end

      Doocr.debug_fprint("\n")
    end

    CDoom.i_net_cmd
  end

  #
  # h_get_packet
  # Returns false if no packet is waiting
  #
  def self.h_get_packet : CDoom::DoomBool
    if Doocr.reboundpacket != 0
      Doocr.netbuffer.copy_from(Doocr.reboundstore.to_unsafe, 1)
      Doocr.doomcom.value.remotenode = 0
      Doocr.reboundpacket = 0
      return 1
    end

    return 0 if Doocr.netgame == 0

    return 0 if Doocr.demoplayback != 0

    Doocr.doomcom.value.command = CDoom::Command::GET
    CDoom.i_net_cmd

    return 0 if Doocr.doomcom.value.remotenode == -1
    if Doocr.doomcom.value.datalength != CDoom.net_buffer_size
      if Doocr.debugfile
        Doocr.debug_fprint("bad packet length ")
        Doocr.debug_fprint(CDoom.doom_itoa(Doocr.doomcom.value.datalength, 10))
        Doocr.debug_fprint("\n")
      end
      return 0
    end

    if CDoom.net_buffer_checksum != Doocr.netbuffer.value.checksum & NCMD_CHECKSUM
      if Doocr.debugfile
        Doocr.debug_fprint("bad packet checksum\n")
      end
      return 0
    end

    if Doocr.debugfile
      if Doocr.netbuffer.value.checksum & NCMD_SETUP != 0
        Doocr.debug_fprint("setup packet\n")
      else
        realretrans = -1
        if Doocr.netbuffer.value.checksum & NCMD_RETRANSMIT != 0
          realretrans = CDoom.expand_tics(Doocr.netbuffer.value.retransmitfrom)
        end

        Doocr.debug_fprint("get ")
        Doocr.debug_fprint(CDoom.doom_itoa(Doocr.doomcom.value.remotenode, 10))
        Doocr.debug_fprint(" = (")
        Doocr.debug_fprint(CDoom.doom_itoa(CDoom.expand_tics(Doocr.netbuffer.value.starttic), 10))
        Doocr.debug_fprint(" + ")
        Doocr.debug_fprint(CDoom.doom_itoa(Doocr.netbuffer.value.numtics, 10))
        Doocr.debug_fprint(", R ")
        Doocr.debug_fprint(CDoom.doom_itoa(realretrans, 10))
        Doocr.debug_fprint(")[")
        Doocr.debug_fprint(CDoom.doom_itoa(Doocr.doomcom.value.datalength, 10))
        Doocr.debug_fprint("]")

        Doocr.doomcom.value.datalength.times do |i|
          Doocr.debug_fprint(CDoom.doom_itoa(Doocr.netbuffer.as(UInt8*)[i], 10))
          Doocr.debug_fprint(" ")
        end
        Doocr.debug_fprint("\n")
      end
    end
    return 1
  end

  #
  # get_packets
  #
  def self.get_packets
    while CDoom.h_get_packet != 0
      next if Doocr.netbuffer.value.checksum & HANDSHAKE_FLAGS != 0
      # puts "get_packets: Got packet with checksum #{Doocr.netbuffer.value.checksum}"

      netconsole = (Doocr.netbuffer.value.player & ~PL_DRONE).to_i32
      netnode = Doocr.doomcom.value.remotenode

      next if netconsole >= CDoom::MAXPLAYERS
      next if netnode < 0 || netnode >= CDoom::MAXNETNODES

      # to save bytes, only the low byte of tic numbers are sent
      # Figure out what the rest of the bytes are
      realstart = CDoom.expand_tics(Doocr.netbuffer.value.starttic)
      realend = realstart + Doocr.netbuffer.value.numtics

      # check for exiting the game
      if Doocr.netbuffer.value.checksum & NCMD_EXIT != 0
        next if Doocr.nodeingame[netnode] == 0
        Doocr.nodeingame[netnode] = 0
        Doocr.playeringame[netconsole] = 0
        Doocr.exitmsg = "Player #{netconsole + 1} left the game"
        (@@players.to_unsafe + Doocr.consoleplayer).value.message = Doocr.exitmsg.to_unsafe
        if netconsole != Doocr.consoleplayer
          # Despawn the player
          g_despawn_player(netconsole)
        end
        CDoom.g_check_demo_status if Doocr.demorecording != 0
        next
      end

      # check for a remote game kill
      CDoom.i_error("Error: Killed by network driver") if Doocr.netbuffer.value.checksum & NCMD_KILL != 0

      Doocr.nodeforplayer[netconsole] = netnode

      # check for retransmit request
      if Doocr.resendcount[netnode] <= 0 &&
         (Doocr.netbuffer.value.checksum & NCMD_RETRANSMIT) != 0
        Doocr.resendto[netnode] = CDoom.expand_tics(Doocr.netbuffer.value.retransmitfrom)
        if Doocr.debugfile
          Doocr.debug_fprint("retransmit from ")
          Doocr.debug_fprint(CDoom.doom_itoa(Doocr.resendto[netnode], 10))
          Doocr.debug_fprint("\n")
        end
        Doocr.resendcount[netnode] = RESENDCOUNT
      else
        Doocr.resendcount[netnode] = Doocr.resendcount[netnode] - 1
      end

      # check for out of order / duplicated packet
      next if realend == Doocr.nettics[netnode]

      if realend < Doocr.nettics[netnode]
        if Doocr.debugfile
          Doocr.debug_fprint("out of order packet (")
          Doocr.debug_fprint(CDoom.doom_itoa(realstart, 10))
          Doocr.debug_fprint(" + ")
          Doocr.debug_fprint(CDoom.doom_itoa(Doocr.netbuffer.value.numtics, 10))
          Doocr.debug_fprint(")\n")
        end
        next
      end

      # check for a missed packet
      if realstart > Doocr.nettics[netnode]
        # stop processing until the other system resends the missed tics
        if Doocr.debugfile
          Doocr.debug_fprint("missed tics from ")
          Doocr.debug_fprint(CDoom.doom_itoa(netnode, 10))
          Doocr.debug_fprint(" (")
          Doocr.debug_fprint(CDoom.doom_itoa(realstart, 10))
          Doocr.debug_fprint(" - ")
          Doocr.debug_fprint(CDoom.doom_itoa(Doocr.nettics[netnode], 10))
          Doocr.debug_fprint(")\n")
        end
        Doocr.remoteresend[netnode] = 1
        next
      end

      # update command store from the packet
      Doocr.remoteresend[netnode] = 0

      start = Doocr.nettics[netnode] - realstart
      src = Doocr.netbuffer.value.cmds.to_unsafe + start

      while Doocr.nettics[netnode] < realend
        # puts "get_packet: Copying tics"
        dest = (Doocr.netcmds.to_unsafe + netconsole).value.to_unsafe + (Doocr.nettics[netnode] % CDoom::BACKUPTICS)
        Doocr.nettics[netnode] = Doocr.nettics[netnode] + 1
        dest.copy_from(src, 1)
        src += 1
      end
    end
  end

  #
  # net_update
  # Builds ticcmds for console player,
  # sends out a packet
  #
  def self.net_update
    # Packet Punching
    if @@punch_countdown > 0
      punch_peers
      @@punch_countdown -= 1
    end

    # check time
    nowtime = CDoom.i_get_time // Doocr.ticdup
    newtics = nowtime - Doocr.gametime
    Doocr.gametime = nowtime

    if newtics > 0 # something new to update
      if Doocr.skiptics <= newtics
        newtics -= Doocr.skiptics
        Doocr.skiptics = 0
      else
        Doocr.skiptics -= newtics
        newtics = 0
      end

      Doocr.netbuffer.value.player = Doocr.consoleplayer

      # build new ticcmds for console player
      gameticdiv = Doocr.gametic // Doocr.ticdup
      newtics.times do |i|
        remaining = newtics - i
        break if Doocr.maketic - gameticdiv >= CDoom::BACKUPTICS // 2 - 1 # can't hold any more

        mouse_step = Raylib::Vector2.new(
          x: @@mouse_queued.x // remaining,
          y: @@mouse_queued.y // remaining)
        @@mouse_queued = Raylib::Vector2.new(
          x: @@mouse_queued.x - mouse_step.x,
          y: @@mouse_queued.y - mouse_step.y)

        i_start_tic(mouse_step)
        CDoom.d_process_events

        CDoom.g_build_ticcmd(Doocr.localcmds.to_unsafe + Doocr.maketic % CDoom::BACKUPTICS)
        Doocr.maketic += 1
      end

      return if Doocr.singletics != 0 # singletic update is syncronous

      # send the packet to the other nodes
      Doocr.doomcom.value.numnodes.times do |i|
        # puts "net_update : Sending packets to other nodes"
        if Doocr.nodeingame[i] != 0
          Doocr.netbuffer.value.starttic = Doocr.resendto[i]
          realstart = Doocr.resendto[i]
          Doocr.netbuffer.value.numtics = Doocr.maketic - realstart
          if Doocr.netbuffer.value.numtics > CDoom::BACKUPTICS
            CDoom.i_error("Error: net_update: netbuffer.value.numtics > BACKUPTICS")
          end

          Doocr.resendto[i] = Doocr.maketic - Doocr.doomcom.value.extratics

          Doocr.netbuffer.value.numtics.times do |j|
            (Doocr.netbuffer.value.cmds.to_unsafe + j).copy_from(
              Doocr.localcmds.to_unsafe + ((realstart + j) % CDoom::BACKUPTICS), 1)
          end

          if Doocr.remoteresend[i] != 0
            Doocr.netbuffer.value.retransmitfrom = Doocr.nettics[i]
            CDoom.h_send_packet(i, NCMD_RETRANSMIT)
          else
            Doocr.netbuffer.value.retransmitfrom = 0
            CDoom.h_send_packet(i, 0)
          end
        end
      end
    end
    # listen for other packets
    CDoom.get_packets
  end

  #
  # check_abort
  #
  def self.check_abort
    stoptic = CDoom.i_get_time + 2
    while CDoom.i_get_time < stoptic
      i_start_tic
    end

    i_start_tic
    while Doocr.eventtail != Doocr.eventhead
      ev = Doocr.events.to_unsafe + Doocr.eventtail
      if ev.value.type == CDoom::Evtype::Keydown && ev.value.data1 == CDoom::KEY_ESCAPE
        CDoom.i_error("Error: Network game synchronization aborted.")
      end
      Doocr.eventtail += 1
      Doocr.eventtail = (Doocr.eventtail) & (CDoom::MAXEVENTS - 1)
    end
  end

  @@punch_countdown = 0

  def self.punch_peers
    @@sendaddress.each_with_index do |addr, i|
      next unless addr
      begin
        @@insocket.try &.send(Bytes.new(1) { 0_u8 }, to: addr)
      rescue
      end
    end
  end

  @@text_bounce_x : Int32 = rand(0...CDoom::SCREENHEIGHT)
  @@text_bounce_y : Int32 = rand(0...CDoom::SCREENWIDTH)
  @@text_bounce_x_direction : Int32 = 2 * [-1, 1].sample
  @@text_bounce_y_direction : Int32 = 2 * [-1, 1].sample

  def self.m_bounce_text(bounds_x_left : Int32, bounds_x_right : Int32, bounds_y_top : Int32, bounds_y_bottom : Int32, text : String)
    bounds_x_right -= m_string_width(text)
    bounds_y_bottom -= 8

    @@text_bounce_x = @@text_bounce_x.clamp(bounds_x_left, bounds_x_right)
    @@text_bounce_y = @@text_bounce_y.clamp(bounds_y_top, bounds_y_bottom)

    @@text_bounce_x_direction *= (
      @@text_bounce_x <= bounds_x_left || @@text_bounce_x >= bounds_x_right ? -1 : 1
    )

    @@text_bounce_y_direction *= (
      @@text_bounce_y <= bounds_y_top || @@text_bounce_y >= bounds_y_bottom ? -1 : 1
    )

    @@text_bounce_x += @@text_bounce_x_direction
    @@text_bounce_y += @@text_bounce_y_direction
    m_write_text(@@text_bounce_x, @@text_bounce_y, text)
  end

  def self.net_frame(top_text : String, bounce_text : String)
    Doocr.screens[0].clear(CDoom::SCREENWIDTH * CDoom::SCREENHEIGHT)
    m_write_text((CDoom::SCREENWIDTH - m_string_width(top_text))//2, 0, top_text)
    m_bounce_text(1, CDoom::SCREENWIDTH - 1, 8, CDoom::SCREENHEIGHT - 1, bounce_text)
    doom_draw
    check_abort
  end

  # The entry point for a client's net connection
  def self.client_net_start
    i_error("Error: client_net_start: Host IP is not valid!") unless @@sendaddress[1]
    loop do
      net_frame("Press Escape to exit", "Searching for server")

      # Send out connection request to server and wait for server response
      Doocr.netbuffer.value.retransmitfrom = 69
      Doocr.netbuffer.value.starttic = 19
      Doocr.netbuffer.value.numtics = 0
      h_send_packet(1, NCMD_CONNECT) # Assume second node is host
      next if CDoom.h_get_packet == 0

      # Setup packet from server
      if Doocr.netbuffer.value.checksum & NCMD_SETUP != 0
        if Doocr.netbuffer.value.player != NETVERSION
          CDoom.i_error("Error: Different DOOM versions cannot play a net game!")
        end

        # Collect game info from server
        Doocr.startskill = CDoom::Skill.new(Doocr.netbuffer.value.retransmitfrom & 15)
        Doocr.deathmatch = (Doocr.netbuffer.value.retransmitfrom & 0xc0) >> 6
        Doocr.nomonsters = ((Doocr.netbuffer.value.retransmitfrom & 0x20) > 0).to_unsafe
        Doocr.respawnparm = ((Doocr.netbuffer.value.retransmitfrom & 0x10) > 0).to_unsafe
        Doocr.startmap = Doocr.netbuffer.value.starttic & 0x3f
        Doocr.startepisode = Doocr.netbuffer.value.starttic >> 6

        packed = Doocr.netbuffer.value.cmds.to_unsafe.as(UInt8*)
        Doocr.doomcom.value.ticdup = packed.value
        packed += 1
        Doocr.doomcom.value.extratics = packed.value
        packed += 1

        packed += 6 # Rest of ticcmd

        # SHA256 hash. Should be 32 bytes/4 tics
        bytes = Bytes.new(32)
        32.times do |i|
          bytes[i] = packed.value
          packed += 1
        end

        data_digest_matching = bytes == get_data_digest.final

        unless data_digest_matching
          Doocr.netbuffer.value.numtics = 0

          loop do
            h_send_packet(1, NCMD_INVALID_DIGEST)
            net_frame("Press Escape to exit", "ERROR: Incompatible Data Files")
          end
        end

        loop do
          # Send ready packet and wait for server IP distribution and netgame start
          net_frame("Press Escape to exit", "Connected!")
          Doocr.netbuffer.value.retransmitfrom = 19
          Doocr.netbuffer.value.starttic = 69
          Doocr.netbuffer.value.numtics = 0
          h_send_packet(1, NCMD_READY_CLIENT)

          while CDoom.h_get_packet != 0
            # Host is sending ips
            if Doocr.netbuffer.value.checksum & NCMD_DISTRIBUTE != 0
              net_frame("Press Escape to exit", "Gathering IPs")
              if Doocr.netbuffer.value.retransmitfrom != 19 ||
                 Doocr.netbuffer.value.starttic != 69
                i_error("Error: client_net_start: Host sent bad IP distribution!")
              end

              numips = Doocr.netbuffer.value.numtics
              ipnums = Doocr.netbuffer.value.cmds.to_unsafe.as(UInt8*)
              Doocr.doomcom.value.consoleplayer = Doocr.netbuffer.value.player
              Doocr.consoleplayer = Doocr.doomcom.value.consoleplayer

              numips.times do |i|
                # Load other client's IP addresses
                Doocr.doomcom.value.numnodes = Doocr.doomcom.value.numnodes + 1
                Doocr.doomcom.value.numplayers = Doocr.doomcom.value.numplayers + 1
                @@sendaddress[i + 2] = Socket::IPAddress.v4(
                  ipnums[0], ipnums[1], ipnums[2], ipnums[3],
                  port: ipnums[4].to_u16 + (ipnums[5].to_u16 << 8))
                ipnums += 6
              end
              return
            end
          end
        end
      end
    end
  end

  # The entry point for the server's net connection
  def self.server_net_start
    data_digest = get_data_digest.final

    # key player, send the setup info
    loop do
      Doocr.doomcom.value.numnodes.times do |i|
        next if @@server_ready_clients[i] == ClientReadyStatus::Ready # Client already ready
        # Send setup packets
        Doocr.netbuffer.value.retransmitfrom = Doocr.startskill
        if Doocr.deathmatch != 0
          Doocr.netbuffer.value.retransmitfrom = Doocr.netbuffer.value.retransmitfrom | (Doocr.deathmatch << 6)
        end
        if Doocr.nomonsters != 0
          Doocr.netbuffer.value.retransmitfrom = Doocr.netbuffer.value.retransmitfrom | 0x20
        end
        if Doocr.respawnparm != 0
          Doocr.netbuffer.value.retransmitfrom = Doocr.netbuffer.value.retransmitfrom | 0x10
        end
        Doocr.netbuffer.value.starttic = Doocr.startepisode * 64 + Doocr.startmap
        Doocr.netbuffer.value.player = NETVERSION
        Doocr.netbuffer.value.numtics = 1 + 4 # Extra setup info + sha256 digest
        packed = Doocr.netbuffer.value.cmds.to_unsafe.as(UInt8*)
        packed.value = Doocr.doomcom.value.ticdup.to_u8!
        packed += 1
        packed.value = Doocr.doomcom.value.extratics.to_u8!
        packed += 1

        packed += 6 # Rest of ticcmd

        # SHA256 hash. Should be 32 bytes/4 tics
        data_digest.each do |byte|
          packed.value = byte
          packed += 1
        end

        CDoom.h_send_packet(i, NCMD_SETUP)
      end

      # Handle every packet queued since the last frame, not just one
      while h_get_packet == 1
        # Client connection request
        if Doocr.netbuffer.value.checksum & NCMD_CONNECT != 0 &&
           Doocr.doomcom.value.remotenode == Doocr.doomcom.value.numplayers
          Doocr.doomcom.value.numnodes = Doocr.doomcom.value.numnodes + 1
          Doocr.doomcom.value.numplayers = Doocr.doomcom.value.numplayers + 1
        end

        # Client ready
        node = Doocr.doomcom.value.remotenode
        if Doocr.netbuffer.value.checksum & NCMD_READY_CLIENT != 0 &&
           node > 0 && node < CDoom::MAXNETNODES &&
           @@server_ready_clients[node] == ClientReadyStatus::NotReady &&
           Doocr.netbuffer.value.retransmitfrom == 19 &&
           Doocr.netbuffer.value.starttic == 69 &&
           Doocr.netbuffer.value.numtics == 0
          @@server_ready_clients[node] = ClientReadyStatus::Ready
        end
      end

      clients_ready = true
      Doocr.doomcom.value.numnodes.times do |i|
        clients_ready = false if @@server_ready_clients[i] == ClientReadyStatus::NotReady
      end

      # Runs every iteration. check_abort inside net_frame is the pacing (~29 ms)
      if clients_ready
        net_frame("Press space to start or Escape to exit", "#{Doocr.doomcom.value.numnodes - 1} player#{
  Doocr.doomcom.value.numnodes != 2 ? "s" : ""
} connected")
      else
        net_frame("Press Escape to exit", "Waiting for clients")
      end

      next unless clients_ready
      if Raylib::KeyboardKey::Space.down? ||
         Doocr.doomcom.value.numnodes >= CDoom::MAXPLAYERS
        # Distribute ips
        Doocr.netbuffer.value.retransmitfrom = 19
        Doocr.netbuffer.value.starttic = 69

        # Build ips into ticcmds

        # Send out
        Doocr.doomcom.value.numnodes.times do |i|
          Doocr.netbuffer.value.player = i
          Doocr.netbuffer.value.numtics = 0
          ipnums = Doocr.netbuffer.value.cmds.to_unsafe.as(UInt8*)

          @@sendaddress.each do |add|
            next if !add || add == @@sendaddress[i]
            add.address.split('.').map(&.to_i.to_u8!).each do |ipnum|
              ipnums.value = ipnum
              ipnums += 1
            end
            ipnums.value = (add.port & 0xff).to_u8
            ipnums += 1
            ipnums.value = (add.port >> 8).to_u8
            ipnums += 1
            Doocr.netbuffer.value.numtics = Doocr.netbuffer.value.numtics + 1 # A bit lazy, no?
          end

          # Blast ips
          50.times do
            h_send_packet(i, NCMD_DISTRIBUTE)
          end
        end
        return
      end
    end
  end

  #
  # d_arbitrate_net_start
  #
  def self.d_arbitrate_net_start
    Doocr.autostart = 1

    if Doocr.doomcom.value.consoleplayer != 0
      client_net_start
    else
      server_net_start
    end
  end

  #
  # d_check_net_game
  # Works out player numbers among the net participants
  #
  def self.d_check_net_game
    CDoom::MAXNETNODES.times do |i|
      Doocr.nodeingame[i] = 0
      Doocr.nettics[i] = 0
      Doocr.remoteresend[i] = 0 # set when local needs tics
      Doocr.resendto[i] = 0     # which tic to start sending
    end

    # i_init_network sets doomcom and netgame
    CDoom.i_init_network
    CDoom.i_error("Error: Doomcom buffer invalid!") if Doocr.doomcom.value.id != CDoom::DOOMCOM_ID

    Doocr.netbuffer = pointerof(Doocr.doomcom.value.@data)
    Doocr.consoleplayer = Doocr.doomcom.value.consoleplayer
    Doocr.displayplayer = Doocr.consoleplayer
    CDoom.d_arbitrate_net_start if Doocr.netgame != 0
    puts "startskill: #{Doocr.startskill} | deathmatch: #{Doocr.deathmatch}" +
         " | startmap: #{Doocr.startmap} | startepisode: #{Doocr.startepisode}"
    print "ticdup: #{Doocr.doomcom.value.ticdup} | extratic: #{Doocr.doomcom.value.extratics} | "

    # read values out of doomcom
    Doocr.ticdup = Doocr.doomcom.value.ticdup
    Doocr.maxsend = CDoom::BACKUPTICS // (2 * Doocr.ticdup) - 1
    Doocr.maxsend = 1 if Doocr.maxsend < 1

    Doocr.doomcom.value.numplayers.times { |i| Doocr.playeringame[i] = 1 }
    Doocr.doomcom.value.numnodes.times { |i| Doocr.nodeingame[i] = 1 }
    @@punch_countdown = 70

    puts "player #{Doocr.consoleplayer + 1} of #{Doocr.doomcom.value.numplayers}" +
         " (#{Doocr.doomcom.value.numnodes} nodes)"
  end

  #
  # d_quit_net_game
  # Called before quitting to leave a net game
  # without hanging the other players
  #
  def self.d_quit_net_game
    Doocr.debugfile.try(&.close)

    return if Doocr.netgame == 0 || Doocr.usergame == 0 || Doocr.consoleplayer == -1 || Doocr.demoplayback == 1

    # send a bunch of packets for security
    Doocr.netbuffer.value.player = Doocr.consoleplayer
    Doocr.netbuffer.value.numtics = 0
    4.times do |i|
      (Doocr.doomcom.value.numnodes - 1).times do |j|
        j += 1
        CDoom.h_send_packet(j, NCMD_EXIT) if Doocr.nodeingame[j] != 0
        CDoom.i_wait_vbl(1)
      end
    end
  end

  def self.doom_htons(x : Int16) : Int16
    NEEDS_BYTE_SWAP ? x.byte_swap : x
  end

  def self.doom_htonl(x : UInt32) : UInt32
    NEEDS_BYTE_SWAP ? x.byte_swap : x
  end

  def self.udp_socket : UDPSocket
    begin
      UDPSocket.new(Socket::Family::INET)
    rescue ex
      i_error("Error: can't create socket: #{ex.message}")
      raise ex
    end
  end

  def self.bind_to_local_port(socket : UDPSocket, port : Int32)
    begin
      socket.bind("0.0.0.0", port)
    rescue ex
      i_error("Error: bind_to_local_port: bind: #{ex.message}")
    end
  end

  def self.packet_send
    # sock = @@sendsocket
    # Use insocket because in and out ports will both be doomport
    # Helps prevent bugs on lan
    sock = @@insocket
    return unless sock
    dest = @@sendaddress[Doocr.doomcom.value.remotenode]
    return unless dest

    sw = CDoom::Doomdata.new

    # puts "SEND : Sending packet to #{dest.address}"

    # byte swap
    sw.checksum = doom_htonl(Doocr.netbuffer.value.checksum)
    sw.player = Doocr.netbuffer.value.player
    sw.retransmitfrom = Doocr.netbuffer.value.retransmitfrom
    sw.starttic = Doocr.netbuffer.value.starttic
    sw.numtics = Doocr.netbuffer.value.numtics
    c = 0
    while c < Doocr.netbuffer.value.numtics
      (sw.cmds.to_unsafe + c).value.forwardmove = Doocr.netbuffer.value.cmds[c].forwardmove
      (sw.cmds.to_unsafe + c).value.sidemove = Doocr.netbuffer.value.cmds[c].sidemove
      (sw.cmds.to_unsafe + c).value.angleturn = doom_htons(Doocr.netbuffer.value.cmds[c].angleturn)
      (sw.cmds.to_unsafe + c).value.consistancy = doom_htons(Doocr.netbuffer.value.cmds[c].consistancy)
      (sw.cmds.to_unsafe + c).value.chatchar = Doocr.netbuffer.value.cmds[c].chatchar
      (sw.cmds.to_unsafe + c).value.buttons = Doocr.netbuffer.value.cmds[c].buttons
      c += 1
    end

    bytes = Bytes.new(pointerof(sw).as(UInt8*), Doocr.doomcom.value.datalength)
    begin
      c = sock.send(bytes, to: dest)
    rescue ex
      # i_error("Error: packet_send: Failed to send packet to #{dest.address}:#{dest.port}")
      STDERR.puts "packet_send: #{dest.address}:#{dest.port}: #{ex.message}"
    end
  end

  @@first = true

  def self.packet_get
    sock = @@insocket
    unless sock
      Doocr.doomcom.value.remotenode = -1
      return
    end

    select
    when result = @@recv_channel.receive
      sw, c, fromaddress = result
    else
      Doocr.doomcom.value.remotenode = -1
      return
    end

    if @@first
      # puts "len=#{c}=[0x#{sw.checksum.to_s(16)} 0x#{sw.player.to_s(16)}]"
    end
    @@first = false

    i = 0
    while i < Doocr.doomcom.value.numnodes
      addr = @@sendaddress[i]
      # Address is valid/loaded
      if addr && addr.address == fromaddress.address
        break
      end
      i += 1
    end

    # A client's data files don't match, disconnect them
    if doom_htonl(sw.checksum) & NCMD_INVALID_DIGEST != 0
      # Unless client is already disconnected
      if i < @@doomcom.value.numnodes
        # Drop the node and pad the lists back to full size
        @@sendaddress.delete_at(i)
        @@sendaddress << nil
        @@server_ready_clients.delete_at(i)
        @@server_ready_clients << ClientReadyStatus::NoClient

        @@doomcom.value.numnodes -= 1
        @@doomcom.value.numplayers -= 1
      end

      # No usable packet, so h_get_packet doesn't reuse stale data
      @@doomcom.value.remotenode = -1
      return
    end

    # Received address is not loaded, or invalid
    if i == Doocr.doomcom.value.numnodes
      # Not server
      if Doocr.doomcom.value.consoleplayer != 0
        # puts "GET : Invalid ip"
        Doocr.doomcom.value.remotenode = -1
        return
      end
      if Doocr.doomcom.value.numnodes < CDoom::MAXPLAYERS
        # We have room, return if invalid data
        if doom_htonl(sw.checksum) & NCMD_CONNECT != 0 &&
           sw.retransmitfrom == 69 && sw.starttic == 19 &&
           sw.numtics == 0
          # Add it in

          @@sendaddress[i] = fromaddress
          @@server_ready_clients[i] = ClientReadyStatus::NotReady
        else
          Doocr.doomcom.value.remotenode = -1
          return # Invalid
        end
      end
    end

    # puts "GET : Got valid packet from #{fromaddress.address}"
    Doocr.doomcom.value.remotenode = i
    Doocr.doomcom.value.datalength = c.to_i16!

    Doocr.netbuffer.value.checksum = doom_htonl(sw.checksum)
    Doocr.netbuffer.value.player = sw.player
    Doocr.netbuffer.value.retransmitfrom = sw.retransmitfrom
    Doocr.netbuffer.value.starttic = sw.starttic
    Doocr.netbuffer.value.numtics = sw.numtics

    Doocr.netbuffer.value.numtics.times do |c|
      (Doocr.netbuffer.value.cmds.to_unsafe + c).value.forwardmove = sw.cmds[c].forwardmove
      (Doocr.netbuffer.value.cmds.to_unsafe + c).value.sidemove = sw.cmds[c].sidemove
      (Doocr.netbuffer.value.cmds.to_unsafe + c).value.angleturn = doom_htons(sw.cmds[c].angleturn)
      (Doocr.netbuffer.value.cmds.to_unsafe + c).value.consistancy = doom_htons(sw.cmds[c].consistancy)
      (Doocr.netbuffer.value.cmds.to_unsafe + c).value.chatchar = sw.cmds[c].chatchar
      (Doocr.netbuffer.value.cmds.to_unsafe + c).value.buttons = sw.cmds[c].buttons
    end
  end

  def self.get_local_address : Int32
    hostname = System.hostname
    hostentry = Socket::Addrinfo.resolve(hostname, nil,
      family: Socket::Family::INET, type: Socket::Type::DGRAM).first?

    i_error("Error: get_local_address : get_host_by_name: couldn't get local host") unless hostentry

    octets = hostentry.not_nil!.ip_address.address.split('.').map(&.to_u32)
    (octets[0] | (octets[1] << 8) | (octets[2] << 16) | (octets[3] << 24)).to_i32!
  end

  def self.i_init_network
    Doocr.doomcom = GC.malloc(sizeof(typeof(Doocr.doomcom.value))).as(Pointer(CDoom::Doomcom))
    CDoom.doom_memset(Doocr.doomcom, 0, sizeof(typeof(Doocr.doomcom.value)))

    # set up for network
    i = ARGV.index("-dup")
    if i && i < ARGV.size - 1
      Doocr.doomcom.value.ticdup = ARGV[i + 1][0] - '0'
      Doocr.doomcom.value.ticdup = 1 if Doocr.doomcom.value.ticdup < 1
      Doocr.doomcom.value.ticdup = 9 if Doocr.doomcom.value.ticdup > 9
    else
      Doocr.doomcom.value.ticdup = 1
    end

    Doocr.doomcom.value.extratics = 0
    ARGV.index("-extratic").try do |p|
      if p = ARGV[p + 1]?
        Doocr.doomcom.value.extratics = p.to_i.to_u8!
        Doocr.doomcom.value.extratics = 4 if Doocr.doomcom.value.extratics > 4
      else
        # Set to one if no number is provided
        Doocr.doomcom.value.extratics = 1
      end
    end

    p = ARGV.index("-port")
    if p && p < ARGV.size - 1
      @@doomport = ARGV[p + 1].to_i
      puts "using alternate port #{@@doomport}"
    end

    # parse network game options,
    #  -net <host>
    i = ARGV.index("-net")
    unless i
      # single player game
      Doocr.netgame = 0
      Doocr.doomcom.value.id = CDoom::DOOMCOM_ID
      Doocr.doomcom.value.numplayers = 1
      Doocr.doomcom.value.numnodes = 1
      Doocr.doomcom.value.consoleplayer = 0
      Doocr.deathmatch = 0
      Doocr.consoleplayer = 0
      return
    end

    @@netsend = ->packet_send
    @@netget = ->packet_get
    Doocr.netgame = 1

    Doocr.doomcom.value.numnodes = 1 # this node for sure
    @@server_ready_clients[0] = ClientReadyStatus::Ready

    # Host ip is given, else is host
    if (i += 1) < ARGV.size && ARGV[i][0] != '-'
      arg = ARGV[i]

      @@sendaddress[1] =
        if arg[0] == '.'
          Socket::IPAddress.new(arg[1..], @@doomport)
        else
          hostentry = Socket::Addrinfo.resolve(arg, nil,
            family: Socket::Family::INET, type: Socket::Type::DGRAM).first?

          CDoom.i_error("Error: i_init_network: couldn't find #{arg}") unless hostentry

          Socket::IPAddress.new(hostentry.not_nil!.ip_address.address, @@doomport)
        end
      Doocr.doomcom.value.numnodes = 2       # At least
      Doocr.doomcom.value.consoleplayer = -1 # Setup in d_arbitrate_net_start
    end

    Doocr.doomcom.value.id = CDoom::DOOMCOM_ID
    Doocr.doomcom.value.numplayers = Doocr.doomcom.value.numnodes

    @@insocket = udp_socket()
    bind_to_local_port(@@insocket.not_nil!, @@doomport)

    @@sendsocket = udp_socket()
  end

  def self.i_net_cmd
    case CDoom::Command.new(Doocr.doomcom.value.command.to_i32)
    when CDoom::Command::SEND
      @@netsend.call
    when CDoom::Command::GET
      @@netget.call
    else
      i_error("Error: Bad net cmd: #{CDoom::Command.new(Doocr.doomcom.value.command.to_i32)}")
    end
  end
end
