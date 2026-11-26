# frozen_string_literal: true

module Arcade
  module Core
    # Dependências compartilhadas pelas cenas.
    class Context
      attr_accessor :banco, :theme, :i18n, :terminal, :clock, :perfil, :rng_factory
      attr_reader :sons

      def initialize(banco:, theme:, i18n:, terminal: nil, clock: nil, rng_factory: -> { Random.new })
        @banco = banco
        @theme = theme
        @i18n = i18n
        @terminal = terminal
        @clock = clock
        @rng_factory = rng_factory
        @perfil = nil
        @sons = []
      end

      def tick_rate = clock&.tick_rate || 60
      def ticks_for(seconds) = (seconds * tick_rate).round
      def config = banco.config

      # Som = caractere BEL (\a), só se ativado nas configurações. Enfileirado e emitido no flush.
      def bell
        @sons << "\a" if config['som']
      end

      def drain_sons
        out = @sons.join
        @sons.clear
        out
      end

      # Recarrega o perfil atual dos dados (após gravações).
      def perfil_atual = perfil && banco.perfil(perfil.id)
    end
  end
end
