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

        # Ponto de entrada a partir do menu: jogos com opções abrem a tela de escolha;
        # jogos de aposta exigem saldo para a menor aposta.
        def self.preparar(ctx, game_class)
          info = game_class.info
          if info[:tipo] == :aposta && ctx.perfil_atual.gems < info[:aposta_minima].to_i
            return Mensagem.new(ctx, titulo: ctx.i18n.t(:saldo_insuficiente),
                                     linhas: [ctx.i18n.t(:saldo_insuficiente_texto, min: info[:aposta_minima])],
                                     estilo: :aviso)
          end
          return Opcoes.new(ctx, game_class) if info[:opcoes]

          new(ctx, game_class)
        end

        def initialize(ctx, game_class, modo: :solo, opcoes: {})
          super(ctx)
          @game_class = game_class
          @modo = modo
          @opcoes = opcoes
          extras = {}
          extras[:sessao] = @sessao = Core::SessaoAposta.new(ctx, info) if info[:tipo] == :aposta
          @game = game_class.new(ctx: ctx, rng: ctx.rng_factory.call, modo: modo, **opcoes, **extras)
          @encerrada = false
        end

        def info = @game_class.info

        # Ctrl+C / fechamento: apostas em andamento pagam o que já estava garantido.
        def ao_encerrar
          @game.sair! if @sessao && !@encerrada
        end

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
          aviso = @game.aviso_saida
          return sair_do_jogo unless aviso

          push(Confirmar.new(ctx, titulo: t(:sair_partida), linhas: [aviso]) { |sim| sair_do_jogo if sim })
        end

        def sair_do_jogo
          @game.sair!
          finalizar(@game.resultado_saida)
        end

        def finalizar(resultado)
          @encerrada = true
          return encerrar_sessao if @sessao || resultado.nil?

          recompensa = ctx.banco.registrar_partida(ctx.perfil_atual, info, resultado, modo: @modo)
          replace(Resultado.new(ctx, @game_class, recompensa, modo: @modo, opcoes: @opcoes))
        end

        # Jogos de aposta liquidam cada rodada na hora; ao sair, só mostramos o resumo.
        def encerrar_sessao
          pop
          return if @sessao.nil? || @sessao.rodadas.zero?

          push(Mensagem.new(ctx, titulo: t(:resumo_sessao), estilo: @sessao.liquido.negative? ? :aviso : :ok,
                                 linhas: [t(:resumo_sessao_texto, rodadas: @sessao.rodadas,
                                                                  apostado: @sessao.apostado,
                                                                  retorno: @sessao.retornado,
                                                                  liquido: format('%+d', @sessao.liquido))]))
        end
      end

      # Escolha de modo/dificuldade antes da partida (info[:opcoes]).
      #   opcoes: [{ chave: :modo, titulo: :i18n, valores: [[:solo, :i18n], ...] },
      #            { chave: :dificuldade, ..., se: { modo: :solo } }]
      class Opcoes < Base
        def initialize(ctx, game_class)
          super(ctx)
          @game_class = game_class
          @escolhas = {}
          @etapas = game_class.info[:opcoes]
          @indice = 0
          montar_menu
        end

        def update(events)
          events.each do |e|
            action, value = @menu.handle(e)
            case action
            when :cancel then voltar
            when :select then escolher(value)
            end
            break if manager.current != self
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          header(view, @game_class.info[:nome])
          center(view, 5, t(etapa[:titulo]), :destaque)
          @menu.render(view, 18, 8, 46, theme, gap: 1)
          footer(view, [['↑↓', t(:navegar)], ['Enter', t(:escolher)], ['Esc', t(:voltar)]])
        end

        private

        def etapa = @etapas[@indice]

        def montar_menu
          @menu = Menu.new(etapa[:valores].map { |valor, rotulo| { label: t(rotulo), value: valor } })
        end

        def escolher(valor)
          @escolhas[etapa[:chave]] = valor
          @indice += 1
          @indice += 1 while etapa && !aplicavel?(etapa)
          return iniciar unless etapa

          montar_menu
        end

        def aplicavel?(e) = (e[:se] || {}).all? { |k, v| @escolhas[k] == v }

        def voltar
          return pop if @indice.zero?

          @indice -= 1
          @indice -= 1 while @indice.positive? && !aplicavel?(etapa)
          montar_menu
        end

        def iniciar
          opcoes = @escolhas.dup
          modo = opcoes.delete(:modo) || :solo
          replace(Partida.new(ctx, @game_class, modo: modo, opcoes: opcoes))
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
          view.write(50, y, @rec.pontos.to_s, theme[:destaque])
          if @rec.tipo == :habilidade
            view.write(24, y + 1, t(:gems_base), theme[:sutil])
            view.write(50, y + 1, @rec.gems_base.to_s, theme[:texto])
            view.write(24, y + 2, t(:multiplicador_streak), theme[:sutil])
            view.write(50, y + 2, "x#{@rec.multiplicador}", theme[:texto])
          end
          view.write(24, y + 3, t(:gems_ganhas), theme[:sutil])
          view.write(50, y + 3, "💎 #{format('%+d', gems_mostradas)}", theme[:gema])
          view.write(24, y + 4, t(:saldo), theme[:sutil])
          view.write(50, y + 4, "💎 #{ctx.perfil_atual.gems}", theme[:gema])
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
