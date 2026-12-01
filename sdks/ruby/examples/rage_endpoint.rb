# frozen_string_literal: true

# A Rage endpoint that runs a command in a fresh box. Rage already runs each
# request in a fiber, so the client's Net::HTTP and WebSocket waits yield to
# other requests instead of blocking the process.
require "rage"
require "boxlite"

class SandboxController < RageController::API
  def show
    BoxLite::SimpleBox.open(image: "alpine:latest") do |box|
      result = box.exec("sh", "-c", "printf 'hello from a box'")
      render plain: result.stdout
    end
  end
end
