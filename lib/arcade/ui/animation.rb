# frozen_string_literal: true

module Arcade
  module UI
    # Animação curta medida em ticks. Qualquer tecla deve chamar #skip!.
    class Animation
      attr_reader :elapsed, :duration

      def initialize(duration_ticks)
        @duration = [duration_ticks, 1].max
        @elapsed = 0
      end

      def update
        return false if done?

        @elapsed += 1
        true
      end

      def skip! = (@elapsed = @duration)
      def done? = @elapsed >= @duration
      def progress = @elapsed.fdiv(@duration).clamp(0.0, 1.0)

      # Quantos itens de `total` já devem aparecer.
      def reveal(total) = (progress * total).ceil
    end
  end
end
