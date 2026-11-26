# frozen_string_literal: true

module Arcade
  module Core
    # Registro automático de jogos: toda subclasse de Game com `info` aparece no menu.
    module Registry
      @games = []

      class << self
        def register(klass)
          @games << klass unless @games.include?(klass)
        end

        def unregister(klass) = @games.delete(klass)
        def all = @games.select(&:registered?).sort_by { |g| [g.info[:ordem] || 99, g.info[:nome]] }
        def find(id) = all.find { |g| g.info[:id] == id.to_sym }
      end
    end

    # Interface comum dos jogos.
    #
    #   update(input_events) -> avança um tick com os eventos recebidos
    #   render(canvas)       -> desenha o estado atual
    #   finished?            -> a partida acabou?
    #   result               -> { gems:, pontos:, stats: } (gems brutas; a Economy liquida)
    #
    # A lógica dos jogos não faz puts/gets e recebe `rng:` para ser determinística nos testes.
    class Game
      class << self
        def inherited(subclass)
          super
          Registry.register(subclass)
        end

        # Metadados: id:, nome:, descricao:, tipo: (:habilidade | :aposta), modos:, ordem:
        def info(values = nil)
          @info = { modos: [:solo] }.merge(values).freeze if values
          @info
        end

        def registered? = !@info.nil?
      end

      attr_reader :ctx, :rng, :modo

      def initialize(ctx:, rng: Random.new, modo: :solo, **_opts)
        @ctx = ctx
        @rng = rng
        @modo = modo
        @dirty = true
      end

      def update(_input_events) = raise(NotImplementedError)
      def render(_canvas) = raise(NotImplementedError)
      def finished? = raise(NotImplementedError)
      def result = raise(NotImplementedError)

      # Opcional: jogos que sabem lidar com Esc sozinhos (ex.: confirmar saída) retornam true.
      def handles_escape? = false

      # Resultado ao abandonar a partida no meio (conta como derrota, sem gems).
      def abandon_result = { gems: 0, pontos: 0, stats: { vitoria: false, abandonou: true } }

      # Texto do aviso antes de sair com Esc (nil = sai sem perguntar).
      def aviso_saida = t(:sair_partida_texto)

      # Chamado ao confirmar a saída (ou no Ctrl+C): jogos de aposta liquidam o que já é garantido.
      def sair! = nil

      # Resultado a gravar depois de sair!; jogos de aposta devolvem nil (já liquidaram).
      def resultado_saida = abandon_result

      def dirty? = @dirty
      def invalidate! = (@dirty = true)
      def clean! = (@dirty = false)
      def theme = ctx.theme
      def t(key, **vars) = ctx.i18n.t(key, **vars)
    end
  end
end
