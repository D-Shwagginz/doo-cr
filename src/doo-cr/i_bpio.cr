require "http/web_socket"
require "json"

module Doocr
  BPIO_LOW_VIBRATE         = 0.2
  BPIO_MEDIUM_VIBRATE      = 0.4
  BPIO_MEDIUM_HIGH_VIBRATE = 0.6

  @@main_bpio : Buttplug?

  class Buttplug
    getter devices = {} of Int32 => String
    @vibrators = {} of Int32 => Array(Int32)
    @ws : HTTP::WebSocket
    @id = 1
    @vibrate_until : Time::Instant? = nil

    def initialize(ip : String, port : Int32, name = "doo-cr")
      @ws = HTTP::WebSocket.new(URI.new(scheme: "ws", host: ip, port: port))
      @ws.on_message { |msg| handle(msg) }
      spawn { @ws.run }

      send({RequestServerInfo: {Id: next_id, ClientName: name, MessageVersion: 3}})
    end

    def update
      @vibrate_until.try do |vibrate_until|
        stop if Time.instant > vibrate_until
      end
    end

    def wait_for_device(timeout : Time::Span = 10.seconds) : Bool
      deadline = Time.instant + timeout
      while @devices.empty?
        return false if Time.instant > deadline
        sleep 100.milliseconds # yields so the websocket fiber can run
      end
      true
    end

    # Same strength on every vibration motor
    def vibrate(strength : Float64, length : Time::Span? = nil, device : Int32? = nil)
      length.try { |length| @vibrate_until = Time.instant + length }

      strength = strength.clamp(0.0, 1.0)
      targets = device ? [device] : @devices.keys
      targets.each do |idx|
        motors = @vibrators[idx]? || next
        next if motors.empty?
        send({ScalarCmd: {
          Id: next_id, DeviceIndex: idx,
          Scalars: motors.map { |i| {Index: i, Scalar: strength, ActuatorType: "Vibrate"} },
        }})
      end
    end

    # Different strength per motor, e.g. vibrate([0.8, 0.2]).
    # Motors beyond strengths.size are left untouched.
    def vibrate(strengths : Array(Float64), device : Int32? = nil)
      targets = device ? [device] : @devices.keys
      targets.each do |idx|
        motors = @vibrators[idx]? || next

        scalars = strengths.first(motors.size).map_with_index do |s, n|
          {Index: motors[n], Scalar: s.clamp(0.0, 1.0), ActuatorType: "Vibrate"}
        end
        next if scalars.empty?

        send({ScalarCmd: {Id: next_id, DeviceIndex: idx, Scalars: scalars}})
      end
    end

    def stop
      @vibrate_until = nil

      @devices.keys.each do |idx|
        motors = @vibrators[idx]? || [] of Int32
        unless motors.empty?
          send({ScalarCmd: {
            Id: next_id, DeviceIndex: idx,
            Scalars: motors.map { |i| {Index: i, Scalar: 0.0, ActuatorType: "Vibrate"} },
          }})
        end
        send({StopDeviceCmd: {Id: next_id, DeviceIndex: idx}})
      end
      send({StopAllDevices: {Id: next_id}})
    end

    def close
      stop
      sleep 300.milliseconds
      @ws.close
    end

    private def next_id : Int32
      @id += 1
    end

    private def send(msg)
      @ws.send([msg].to_json)
    end

    private def register_device(d : JSON::Any)
      idx = d["DeviceIndex"].as_i
      @devices[idx] = d["DeviceName"].as_s

      scalars = d["DeviceMessages"]["ScalarCmd"]?.try(&.as_a) || [] of JSON::Any
      @vibrators[idx] = scalars.each_with_index.compact_map do |s, i|
        i if s["ActuatorType"].as_s == "Vibrate"
      end.to_a
    end

    private def handle(raw : String)
      puts "<< #{raw}" if ENV["BP_DEBUG"]? # optional: see everything the server sends

      JSON.parse(raw).as_a.each do |m|
        if info = m["ServerInfo"]?
          ping = info["MaxPingTime"]?.try(&.as_i)
          start_pinger(ping) if ping && ping > 0
          send({RequestDeviceList: {Id: next_id}})
          send({StartScanning: {Id: next_id}})
        elsif list = m["DeviceList"]?
          list["Devices"].as_a.each { |d| register_device(d) }
        elsif added = m["DeviceAdded"]?
          register_device(added)
        elsif removed = m["DeviceRemoved"]?
          idx = removed["DeviceIndex"].as_i
          @devices.delete(idx)
          @vibrators.delete(idx)
        elsif err = m["Error"]?
          STDERR.puts "Buttplug error: #{err["ErrorMessage"]}"
        end
      end
    end

    private def start_pinger(max_ms : Int32)
      spawn do
        loop do
          sleep (max_ms / 2).milliseconds
          break if @ws.closed?
          send({Ping: {Id: next_id}})
        end
      end
    end
  end

  # Setup initface
  def self.bpio_init
    ip = "127.0.0.1"
    port = 12345
    p = ARGV.index("-initfaceip")
    if p && p < ARGV.size - 1
      ip = ARGV[p + 1]
    end
    p = ARGV.index("-initfaceport")
    if p && p < ARGV.size - 1
      port = ARGV[p + 1].to_i
    end

    begin
      @@main_bpio = Buttplug.new(ip, port)
      print "server found - "
    rescue
      puts "server not found."
      @@main_bpio = nil
      return
    end

    if @@main_bpio.try &.wait_for_device(1.seconds)
      puts "device found."
    else
      puts "no devices found."
      i_shutdown_bpio
    end
  end

  def self.i_shutdown_bpio
    @@main_bpio.try &.close
    @@main_bpio = nil
  end
end
