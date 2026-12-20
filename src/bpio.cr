require "http/web_socket"
require "json"

module Doocr
class Buttplug
  getter devices = {} of Int32 => String  # index => name
  @ws : HTTP::WebSocket
  @id = 1
  @ping_ms : Int32? = nil

  def initialize(url = "ws://192.168.68.60::20010", name = "doo-cr")
    @ws = HTTP::WebSocket.new(URI.parse(url))

    @ws.on_message { |msg| handle(msg) }
    spawn { @ws.run }

    send({RequestServerInfo: {Id: next_id, ClientName: name, MessageVersion: 3}})
    send({StartScanning: {Id: next_id}})
  end

  # --- public API: call these from anywhere ---

  def vibrate(strength : Float64, device : Int32? = nil)
    strength = strength.clamp(0.0, 1.0)
    targets = device ? [device] : @devices.keys
    targets.each do |idx|
      send({ScalarCmd: {
        Id: next_id, DeviceIndex: idx,
        Scalars: [{Index: 0, Scalar: strength, ActuatorType: "Vibrate"}],
      }})
    end
  end

  def stop
    send({StopAllDevices: {Id: next_id}})
  end

  def close
    stop
    @ws.close
  end

  # --- internals ---

  private def next_id : Int32
    @id += 1
  end

  private def send(msg)
    @ws.send([msg].to_json)
  end

  private def handle(raw : String)
    JSON.parse(raw).as_a.each do |m|
      if info = m["ServerInfo"]?
        ping = info["MaxPingTime"]?.try(&.as_i)
        start_pinger(ping) if ping && ping > 0
      elsif added = m["DeviceAdded"]?
        @devices[added["DeviceIndex"].as_i] = added["DeviceName"].as_s
      elsif removed = m["DeviceRemoved"]?
        @devices.delete(removed["DeviceIndex"].as_i)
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


def self.testing
  # at startup
  toy = Buttplug.new

  # anywhere else
  toy.vibrate(0.6)    # start
  toy.stop            # stop

  # on shutdown
  toy.close
end
end