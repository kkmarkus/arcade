# frozen_string_literal: true

module Arcade
  module Core
    # Relógio de passo fixo: a lógica avança em ticks de duração constante,
    # independentemente de quanto tempo o desenho levou.
    class Clock
      MAX_TICKS_PER_FRAME = 5
      EPSILON = 1e-9 # evita perder um tick por erro de ponto flutuante

      attr_reader :tick_rate, :tick, :dt

      def self.monotonic = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }

      def initialize(tick_rate: 60, now: Clock.monotonic, sleeper: ->(s) { sleep(s) })
        @tick_rate = tick_rate
        @dt = 1.0 / tick_rate
        @now = now
        @sleeper = sleeper
        @last = @now.call
        @accumulator = 0.0
        @tick = 0
      end

      # Quantos ticks de lógica devem rodar agora (limitado para evitar espiral).
      def ticks_due
        current = @now.call
        @accumulator += current - @last
        @last = current
        due = ((@accumulator + EPSILON) / @dt).floor
        due = MAX_TICKS_PER_FRAME if due > MAX_TICKS_PER_FRAME
        @accumulator -= due * @dt
        @accumulator = 0.0 if @accumulator > @dt * MAX_TICKS_PER_FRAME
        @tick += due
        due
      end

      # Dorme até o próximo tick e devolve quantos ticks rodar (>= 1).
      def wait_ticks
        due = ticks_due
        return due if due.positive?

        @sleeper.call([@dt - @accumulator, 0.001].max)
        [ticks_due, 1].max
      end

      def seconds(ticks) = ticks * @dt
      def ticks_for(seconds) = (seconds * @tick_rate).round
    end
  end
end
