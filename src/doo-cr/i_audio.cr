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
# ==> System audio

module Doocr
  def self.i_set_channels
    # Init internal lookups (raw data, mixing buffer, channels).
    # This function sets up internal lookups used during
    #  the mixing process.
    # This table provides step widths for pitch parameters.
    # I fail to see that this is currently used.
    i = -128
    while i < 128
      Doocr.steptable[i + 128] = ((2**(i / 64.0)) * 65536).floor.to_i32!
      i += 1
    end

    # Generates volume lookup tables
    #  which also turn the unsigned samples
    #  into signed samples.
    128.times do |i|
      256.times do |j|
        Doocr.vol_lookup[i * 256 + j] = (i * (j - 128) * 256) // 127
      end
    end
  end

  # MUSIC API - dummy. Some code from DOS version.
  def self.i_set_music_volume(volume : Int32)
    Doocr.mus_volume = Doocr.snd_music_volume * 8
  end

  def self.i_get_sfx_lump_num(sfx : CDoom::Sfxinfo*) : Int32
    namebuf = uninitialized StaticArray(UInt8, 9)

    CDoom.doom_strcpy(namebuf, "ds")
    CDoom.doom_concat(namebuf, sfx.value.name)
    return CDoom.w_get_num_for_name(namebuf)
  end

  #
  # Starting a sound means adding it
  #  to the current list of active sounds
  #  in the internal channels.
  # As the SFX info struct contains
  #  e.g. a pointer to the raw data,
  #  it is ignored.
  # As our sound handling does not handle
  #  priority, it is ignored.
  # Pitching (that is, increased speed of playback)
  #  is set, but currently not used by mixing.
  #
  def self.i_start_sound(id : Int32, vol : Int32, sep : Int32, pitch : Int32, priority : Int32) : Int32
    # Returns a handle (not used).
    pitch = CDoom::NORM_PITCH if @@randompitch == 0
    id = CDoom.addsfx(id, vol, Doocr.steptable[pitch], sep)
    return id
  end

  def self.i_stop_sound(handle : Int32)
    @@sound_mutex.synchronize do
      CDoom::NUM_CHANNELS.times do |chan|
        if Doocr.channelhandles[chan] == handle && !Doocr.channels[chan].null?
          Doocr.channels[chan] = Pointer(UInt8).null
          break
        end
      end
    end
  end

  def self.i_sound_is_playing(handle : Int32) : Int32
    @@sound_mutex.synchronize do
      CDoom::NUM_CHANNELS.times do |chan|
        return (!Doocr.channels[chan].null?).to_unsafe if Doocr.channelhandles[chan] == handle
      end
    end

    return 0
  end

  #
  # This function loops all active (internal) sound
  #  channels, retrieves a given number of samples
  #  from the raw sound data, modifies it according
  #  to the current (internal) channel parameters,
  #  mixes the per channel samples into the global
  #  mixbuffer, clamping it to the allowed range,
  #  and sets up everything for transferring the
  #  contents of the mixbuffer to the (two)
  #  hardware channels (left and right, that is).
  #
  # This function currently supports only 16bit.
  #
  def self.i_update_sound
    # Left and right channel
    #  are in global mixbuffer, alternating.
    leftout = Doocr.mixbuffer.to_unsafe
    rightout = Doocr.mixbuffer.to_unsafe + 1
    step = 2

    # Determine end, for left channel only
    #  (right channel is implicit).
    leftend = Doocr.mixbuffer.to_unsafe + CDoom::SAMPLECOUNT * step

    @@sound_mutex.synchronize do
      # Mix sounds into the mixing buffer.
      # Loop over step*SAMPLECOUNT,
      #  that is 512 values for two channels.
      while leftout != leftend
        # Reset left/right value.

        dl = 0
        dr = 0

        # Love thy L2 chache - made this a loop.
        # Now more channels could be set at compile time
        #  as well. Thus loop those  channels.
        CDoom::NUM_CHANNELS.times do |chan|
          # Check channel, if active.
          if !Doocr.channels[chan].null?
            # Get the raw data from the channel.
            sample = Doocr.channels[chan].value
            # Add left and right part
            #  for this channel (sound)
            #  to the current data.
            # Adjust volume accordingly.
            dl += Doocr.channelleftvol_lookup[chan][sample]
            dr += Doocr.channelrightvol_lookup[chan][sample]
            # Increment index ???
            Doocr.channelstepremainder[chan] = Doocr.channelstepremainder[chan] + Doocr.channelstep[chan]
            # MSB is next sample???
            Doocr.channels[chan] = Doocr.channels[chan] + (Doocr.channelstepremainder[chan] >> 16)
            # Limit to LSB???
            Doocr.channelstepremainder[chan] = Doocr.channelstepremainder[chan] & (65536 - 1)
            # Check whether we are done.
            Doocr.channels[chan] = Pointer(UInt8).null if Doocr.channels[chan] >= Doocr.channelsend[chan]
          end
        end

        # Clamp to range. Left hardware channel.
        # Has been char instead of short.
        # if (dl > 127) *leftout = 127;
        # else if (dl < -128) *leftout = -128;
        # else *leftout = dl;

        if dl > 0x7fff
          leftout.value = 0x7fff
        elsif dl < -0x8000
          leftout.value = -0x8000
        else
          leftout.value = dl.to_i16!
        end

        # Same for right hardware channel.
        if dr > 0x7fff
          rightout.value = 0x7fff
        elsif dr < -0x8000
          rightout.value = -0x8000
        else
          rightout.value = dr.to_i16!
        end

        # Increment current pointers in mixbuffer.
        leftout += step
        rightout += step
      end
    end
  end

  def self.i_update_sound_params(handle : LibC::Int, vol : LibC::Int, sep : LibC::Int, pitch : LibC::Int)
    @@sound_mutex.synchronize do
      # I fail too see that this is used.
      # Would be using the handle to identify
      #  on which channel the sound might be active,
      #  and resetting the channel parameters.
      CDoom::NUM_CHANNELS.times do |chan|
        # Found channel
        if Doocr.channelhandles[chan] == handle
          pitch = 128 if @@randompitch == 0
          step = Doocr.steptable[pitch]
          Doocr.channelstep[chan] = step.to_u32
          Doocr.channelstart[chan] = Doocr.gametic

          sep += 1

          leftvol = vol - ((vol * sep * sep) >> 16)
          sep = sep - 257
          rightvol = vol - ((vol * sep * sep) >> 16)

          CDoom.i_error("Error: rightvol out of bounds") if rightvol < 0 || rightvol > 127
          CDoom.i_error("Error: leftvol out of bounds") if leftvol < 0 || leftvol > 127

          Doocr.channelleftvol_lookup[chan] = Doocr.vol_lookup.to_unsafe + leftvol*256
          Doocr.channelrightvol_lookup[chan] = Doocr.vol_lookup.to_unsafe + rightvol*256

          break
        end
      end
    end
  end

  def self.i_shutdown_sound
    # # Wait till all pending sounds are finished.
    # hopetill = i_get_time + 1*70 # Give a second to finish

    # print "i_shutdown_sound: Finishing pending sounds..."

    # loop do
    #   done = true

    #   Doocr.num_channels.times do |i|
    #     next if Doocr.channels[i].null?
    #     done = false
    #   end

    #   if done
    #     puts " finished!"
    #     break
    #   end

    #   if i_get_time > hopetill
    #     puts " couldn't finish."
    #     break
    #   end
    # end

    # Done.
    return
  end

  class_getter adlmidi_initialized : Bool = false

  def self.update_audio
    RAudio.init_audio_device
    RAudio.set_master_volume(10.0)
    RAudio.set_audio_stream_buffer_size_default(512)
    @@audio_stream = RAudio.load_audio_stream(CDoom::DOOM_SAMPLERATE, 16, 2)
    RAudio.set_audio_stream_volume(@@audio_stream.not_nil!, 1.0)
    RAudio.play_audio_stream(@@audio_stream.not_nil!)

    @@adl_player = ADLMIDI.adl_init(MIDI_SAMPLE_RATE)
    ADLMIDI.adl_setNumChips(@@adl_player.not_nil!, 4)
    ADLMIDI.adl_setBank(@@adl_player.not_nil!, @@midibank)

    ADLMIDI.adl_setSoftPanEnabled(@@adl_player.not_nil!, @@midismoothpan)

    ADLMIDI.adl_setLoopEnabled(@@adl_player.not_nil!, 1)

    @@adlmidi_initialized = true

    RAudio.set_audio_stream_buffer_size_default(MIDI_BUFFER_SIZE // 2)
    @@music_stream = RAudio.load_audio_stream(MIDI_SAMPLE_RATE, 16, 2)
    RAudio.set_audio_stream_volume(@@music_stream.not_nil!, 1.0)
    RAudio.play_audio_stream(@@music_stream.not_nil!)
    @@music_buffer = Pointer(Int16).malloc(MIDI_BUFFER_SIZE)
    @@midi_tick_accumulator = 0.0

    @@last_time = Raylib.get_time

    loop do
      unless Raylib.window_ready? && RAudio.audio_device_ready? && @@audio_stream && @@adl_player
        sleep 1.millisecond
        next
      end

      @@adl_player.try do |ap|
        select
        when data = @@midi_jobs.receive
          case data[0]
          when MIDIJobs::Play
            ADLMIDI.adl_openData(ap, data[1], data[2])
          when MIDIJobs::Stop
            ADLMIDI.adl_panic(ap)
            ADLMIDI.adl_reset(ap)
          when MIDIJobs::ChangeBank
                ADLMIDI.adl_setBank(ap, data[2])
          when MIDIJobs::SetPanEnabled
            ADLMIDI.adl_setSoftPanEnabled(ap, data[2])
          end
        when timeout(0.seconds)
        end
      end

      now = Raylib.get_time
      @@midi_tick_accumulator += now - @@last_time
      @@last_time = now

      return if @@closing
      unless Doocr.mus_playing == 0
        @@music_stream.try do |m|
          RAudio.set_audio_stream_volume(m, Doocr.snd_music_volume / 15.0)
          @@adl_player.try do |ap|
            if RAudio.audio_stream_processed?(m)
              ADLMIDI.adl_play(ap, MIDI_BUFFER_SIZE, @@music_buffer)
              RAudio.update_audio_stream(m, @@music_buffer, MIDI_BUFFER_SIZE // 2)
            end
          end
        end
      end

      return if @@closing
      @@audio_stream.try do |a|
        RAudio.set_audio_stream_volume(a, @@snd_sfx_volume / 15.0)
        if RAudio.audio_stream_processed?(a)
          RAudio.update_audio_stream(a, doom_get_sound_buffer, 512)
        end
      end
      sleep 1.millisecond
    end

    @@audio_stream.try { |a| RAudio.unload_audio_stream(a) }

    sleep 1.millisecond # Let music stop
    @@music_stream.try { |m| RAudio.unload_audio_stream(m) }
    @@adl_player.try { |ap| ADLMIDI.adl_close(ap) }

    RAudio.close_audio_device
  end

  def self.i_init_sound
    # Initialize external data (all sounds) at start, keep static.
    print "i_init_sound: "

    i = 1
    while i < @@s_sfx.size
      # Alias? Example is the chaingun sound linked to pistol.
      if (@@s_sfx.to_unsafe + i).value.link.null?
        # Load data from WAD file.
        (@@s_sfx.to_unsafe + i).value.data = CDoom.getsfx((@@s_sfx.to_unsafe + i).value.name, @@lengths.to_unsafe + i)
      else
        # Previously loaded already?
        (@@s_sfx.to_unsafe + i).value.data = (@@s_sfx.to_unsafe + i).value.link.value.data
        @@lengths[i] = @@lengths[((@@s_sfx.to_unsafe + i).value.link - @@s_sfx.to_unsafe) // sizeof(CDoom::Sfxinfo)]
      end

      i += 1
    end

    print "Pre-cached all sound data - "

    # Now initialize mixbuffer with zero.
    CDoom::MIXBUFFERSIZE.times { |i| Doocr.mixbuffer[i] = 0 }

    # Finished initialization.
    puts "sound module ready."
  end

  #
  # MUSIC API.
  #
  def self.i_init_music
  end

  def self.i_shutdown_music
  end

  def self.i_play_song(handle : Int32, looping : Int32)
    i_set_music_volume(Doocr.snd_music_volume)
    @@midi_tick_accumulator = 0.0

    Doocr.musicdies = Doocr.gametic + CDoom::TICRATE * 30

    Doocr.mus_loop = looping != 0 ? 1 : 0
    Doocr.mus_playing = 1
    if current_music = @@mus_playing_s_sound
      select
      when @@midi_jobs.send({MIDIJobs::Play, Doocr.mus_data, w_lump_length(current_music.lumpnum)})
      when timeout(1.millisecond)
      end
    end
  end

  def self.i_pause_song(handle : Int32)
    Doocr.mus_playing = 0
  end

  def self.i_resume_song(handle : Int32)
    Doocr.mus_playing = 1 if !Doocr.mus_data.null?
  end

  def self.reset_all_channels
    16.times do |i|
      Doocr.queued_midi_msgs[Doocr.queue_midi_tail % CDoom::MAX_QUEUED_MIDI_MSGS] = 0b10110000_u64 | i.to_u64 | (123_u64 << 8)
      Doocr.queue_midi_tail += 1
    end
  end

  def self.i_stop_song(handle : LibC::Int)
    Doocr.mus_data = Pointer(UInt8).null
    Doocr.mus_delay = 0
    Doocr.mus_offset = 0
    Doocr.mus_playing = 0
    select
      when @@midi_jobs.send({MIDIJobs::Stop, Pointer(UInt8).null, -1})
      when timeout(1.millisecond)
      end


    CDoom.reset_all_channels
  end

  def self.i_unregister_song(handle : LibC::Int)
    CDoom.i_stop_song(handle)
  end

  def self.i_register_song(data : Void*) : LibC::Int
    @@mus_channel_volume.fill(127)

    @@mus_header.read(data.as(UInt8*))
    if (!@@mus_header.id.starts_with?("MUS") || @@mus_header.id.bytes[3] != 0x1A)
      if !@@mus_header.id.starts_with?("MThd")
        # Not a midi either
        return 0
      end
    end

    Doocr.mus_data = data.as(UInt8*)
    Doocr.mus_delay = 0
    Doocr.mus_offset = @@mus_header.score_start
    Doocr.mus_playing = 0

    return 1
  end

  # Is the song playing?
  def self.i_qry_song_playing(handle : LibC::Int) : LibC::Int
    return Doocr.mus_playing
  end

  @@mus_channel_volume = Array(Int32).new(16, 127)
end
