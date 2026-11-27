# frozen_string_literal: true

require_relative 'base'
require_relative '../theme'
require_relative '../i18n'

module Arcade
  module UI
    module Screens
      # Configurações globais. ←→ (ou Enter) troca o valor; cada mudança é aplicada e gravada na hora.
      class Configuracoes < Base
        OPCOES = [
          { chave: 'velocidade', rotulo: :config_velocidade,
            valores: [%w[lenta config_lenta], %w[normal config_normal], %w[rapida config_rapida]] },
          { chave: 'cores', rotulo: :config_cores,
            valores: [%w[auto config_auto], %w[truecolor config_truecolor], %w[16 config_16cores],
                      %w[nenhuma config_sem_cores]] },
          { chave: 'som', rotulo: :config_som, valores: [[true, 'config_ligado'], [false, 'config_desligado']] },
          { chave: 'idioma', rotulo: :config_idioma, valores: I18n::IDIOMAS.map { |codigo, nome| [codigo, nome] } }
        ].freeze

        def initialize(ctx, env: ENV)
          super(ctx)
          @env = env
          @indice = 0
        end

        def update(events)
          events.each do |e|
            case e.key
            when :up then @indice = (@indice - 1) % OPCOES.size
            when :down, :tab then @indice = (@indice + 1) % OPCOES.size
            when :left then mudar(-1)
            when :right, :enter then mudar(1)
            when :esc then return pop
            end
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          header(view, t(:configuracoes))
          OPCOES.each_with_index do |opcao, i|
            y = 5 + (i * 2)
            selecionada = i == @indice
            view.write(10, y, Text.ljust(t(opcao[:rotulo]), 26), theme[selecionada ? :destaque : :texto])
            valor = "‹ #{rotulo_valor(opcao)} ›"
            view.write(38, y, valor, theme[selecionada ? :selecionado : :texto])
          end
          center(view, 15, t(:config_no_color), :aviso) if @env.key?('NO_COLOR') && !@env['NO_COLOR'].to_s.empty?
          center(view, 17, t(:config_dica), :sutil)
          footer(view, [['↑↓', t(:navegar)], ['←→', t(:config_trocar)], ['Esc', t(:voltar)]])
        end

        private

        def atual(opcao) = ctx.config[opcao[:chave]]

        def rotulo_valor(opcao)
          par = opcao[:valores].find { |v, _| v == atual(opcao) } || opcao[:valores].first
          opcao[:chave] == 'idioma' ? par.last : t(par.last.to_sym)
        end

        def mudar(delta)
          opcao = OPCOES[@indice]
          valores = opcao[:valores].map(&:first)
          novo = valores[((valores.index(atual(opcao)) || 0) + delta) % valores.size]
          ctx.banco.atualizar_config(opcao[:chave], novo)
          aplicar(opcao[:chave], novo)
        end

        # Efeito imediato, sem reiniciar o arcade.
        def aplicar(chave, valor)
          case chave
          when 'cores' then ctx.theme = Theme.new(Theme.detect(@env, valor))
          when 'idioma' then ctx.i18n = I18n.new(valor)
          when 'som' then ctx.bell
          end
          manager.invalidate!
        end
      end
    end
  end
end
