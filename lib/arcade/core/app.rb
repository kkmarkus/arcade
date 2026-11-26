# frozen_string_literal: true

require_relative '../ui/canvas'
require_relative '../ui/layout'

module Arcade
  module Core
    # Loop principal: lê input, avança a lógica em ticks fixos e só desenha
    # quando alguma cena ficou suja ou o terminal mudou de tamanho.
    class App
      attr_reader :manager, :canvas

      def initialize(terminal:, input:, clock:, ctx:, manager: SceneManager.new)
        @terminal = terminal
        @input = input
        @clock = clock
        @ctx = ctx
        @manager = manager
        @canvas = UI::Canvas.new(*terminal.size)
      end

      def run(first_scene)
        @manager.push(first_scene)
        @terminal.session { main_loop }
      rescue Interrupt
        @manager.encerrar
      ensure
        @input.close
      end

      # Um passo do loop (público para testes de integração).
      def step(events, ticks: 1)
        if events.any? { |e| e.key == :interrupt }
          @manager.encerrar
          return :quit
        end

        check_resize
        ticks.times do |i|
          break if @manager.empty?

          @manager.update(i.zero? ? events : [])
        end
        draw unless @manager.empty?
        @manager.empty? ? :quit : :ok
      end

      private

      def main_loop
        loop do
          ticks = @clock.wait_ticks
          break if step(@input.poll, ticks: ticks) == :quit
        end
      end

      def check_resize
        w, h = @terminal.size
        return if w == @canvas.width && h == @canvas.height

        @canvas.resize(w, h)
        @manager.invalidate!
      end

      def draw
        sons = @ctx.drain_sons
        @terminal.out.write(sons) unless sons.empty?
        return unless @manager.dirty?

        @canvas.clear
        if UI::Layout.too_small?(@canvas)
          UI::Layout.draw_too_small(@canvas, @ctx.theme, @ctx.i18n)
          @manager.current&.invalidate!
        else
          @manager.render(@canvas)
        end
        @canvas.flush(@terminal.out)
      end
    end
  end
end
