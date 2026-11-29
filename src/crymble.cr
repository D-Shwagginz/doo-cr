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
    state fastmonsters : Bool = false

    def build : CrymbleUI::Widget
      window("Doocr Launcher", 400, 200) do
        menubar do
          menu("Settings") do
            scroll_view do
              vstack do
                checkbox("Fast Monsters", fastmonsters)
              end
            end
          end
        end

        button("Start with Parms") do
          ARGV << "-fast" if fastmonsters

          quit
        end
      end
    end
  end
end
