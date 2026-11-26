# frozen_string_literal: true

require_relative 'base'
require_relative 'dialogs'
require_relative '../animation'

module Arcade
  module UI
    module Screens
      # Hospeda um jogo: repassa input/desenho, trata Esc e, no fim,
      # pede ao Banco para liquidar e gravar a partida (uma única vez).
      class Partida < Core::Scene
        attr_reader :game

        # Ponto de entrada a partir do menu (jogos com opções abrem uma tela de escolha).
        def self.preparar(ctx, game_class)
          new(ctx, game_class)
        end

        def initialize(ctx, game_class, modo: :solo, opcoes: {})
          super(ctx)
          @game_class = game_class
          @modo = modo
          @opcoes = opcoes
          @game = game_class.new(ctx: ctx, rng: ctx.rng_factory.call, modo: modo, **opcoes)
          @encerrada = false
        end

        def info = @game_class.info
        def dirty? = super || @game.dirty?

        def update(events)
          return if @encerrada

          if !@game.handles_escape? && events.any? { |e| e.key == :esc }
            confirmar_saida
            return
          end
          @game.update(events)
          finalizar(@game.result) if @game.finished?
        end

        def render(canvas)
          @game.render(canvas)
          @game.clean!
        end

        private

        def confirmar_saida
          push(Confirmar.new(ctx, titulo: t(:sair_partida), linhas: [t(:sair_partida_texto)]) do |sim|
            finalizar(@game.abandon_result) if sim
          end)
        end

        def finalizar(resultado)
          @encerrada = true
          recompensa = ctx.banco.registrar_partida(ctx.perfil_atual, info, resultado, modo: @modo)
          replace(Resultado.new(ctx, @game_class, recompensa, modo: @modo, opcoes: @opcoes))
        end
      end

      # Resumo da partida. Exibe a Recompensa já calculada — nunca recalcula.
      class Resultado < Base
        def initialize(ctx, game_class, recompensa, modo:, opcoes:)
          super(ctx)
          @game_class = game_class
          @rec = recompensa
          @modo = modo
          @opcoes = opcoes
          @anim = Animation.new(ctx.ticks_for(0.6))
          @menu = Menu.new([{ label: t(:jogar_de_novo), value: :de_novo }, { label: t(:voltar_menu), value: :menu }])
          ctx.bell if @rec.gems.positive?
        end

        def update(events)
          unless @anim.done?
            @anim.skip! if any_key?(events)
            @anim.update
            invalidate!
            return
          end
          events.each do |e|
            action, value = @menu.handle(e)
            next unless action

            return pop if action == :cancel || value == :menu

            return replace(Partida.new(ctx, @game_class, modo: @modo, opcoes: @opcoes))
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          header(view, @game_class.info[:nome])
          titulo, estilo = titulo_resultado
          center(view, 4, titulo, estilo)
          linhas(view)
          @menu.render(view, 28, 17, 24, theme) if @anim.done?
          footer(view, [['↑↓', t(:navegar)], ['Enter', t(:escolher)]])
        end

        private

        def titulo_resultado
          if @rec.tipo == :aposta
            return [t(:saldo_da_rodada, gems: format('%+d', @rec.gems)), @rec.gems.negative? ? :erro : :ok]
          end

          @rec.vitoria ? [t(:vitoria), :ok] : [t(:fim_de_jogo), :aviso]
        end

        def linhas(view)
          gems_mostradas = (@rec.gems * @anim.progress).round
          y = 7
          view.write(24, y, t(:pontos), theme[:sutil])
          view.write(46, y, @rec.pontos.to_s, theme[:destaque])
          if @rec.tipo == :habilidade
            view.write(24, y + 1, t(:gems_base), theme[:sutil])
            view.write(46, y + 1, @rec.gems_base.to_s, theme[:texto])
            view.write(24, y + 2, t(:multiplicador_streak), theme[:sutil])
            view.write(46, y + 2, "x#{@rec.multiplicador}", theme[:texto])
          end
          view.write(24, y + 3, t(:gems_ganhas), theme[:sutil])
          view.write(46, y + 3, "💎 #{format('%+d', gems_mostradas)}", theme[:gema])
          view.write(24, y + 4, t(:saldo), theme[:sutil])
          view.write(46, y + 4, "💎 #{ctx.perfil_atual.gems}", theme[:gema])
          avisos(view, y + 6)
        end

        def avisos(view, y)
          msgs = []
          msgs << t(:limite_diario_atingido, limite: Economy::LIMITE_DIARIO_HABILIDADE) if @rec.limitado
          msgs << t(:dois_jogadores_sem_gems) if @rec.modo.to_s == 'dois_jogadores'
          msgs << t(:streak_agora, n: @rec.streak) if @rec.tipo == :habilidade && @rec.streak.positive?
          pos = Store::Ranking.posicao(ctx.banco.dados, @rec.jogo, ctx.perfil.id)
          msgs << t(:posicao_ranking, pos: pos) if pos && @rec.modo.to_s != 'dois_jogadores'
          msgs.each_with_index { |m, i| center(view, y + i, m, :aviso) }
        end
      end
    end
  end
end
