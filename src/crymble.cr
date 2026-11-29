require "crymble-ui"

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
    def build : CrymbleUI::Widget
      window("Hello", 400, 200) do
        text("Hello, CrymbleUI!")
      end
    end
  end
end
