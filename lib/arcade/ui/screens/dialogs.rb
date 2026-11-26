# frozen_string_literal: true

require_relative 'base'

module Arcade
  module UI
    module Screens
      # Mensagem simples com OK. Fecha com qualquer tecla.
      class Mensagem < Base
        def initialize(ctx, titulo:, linhas:, estilo: :texto, &on_close)
          super(ctx)
          @titulo = titulo
          @linhas = Array(linhas)
          @estilo = estilo
          @on_close = on_close
        end

        def overlay? = true

        def update(events)
          return unless any_key?(events)

          pop
          @on_close&.call
        end

        def draw(view)
          linhas = @linhas.flat_map { |l| Text.wrap(l, 56) }
          h = linhas.size + 5
          top = (view.height - h) / 2
          view.fill(10, top, 60, h)
          Widgets.box(view, 10, top, 60, h, theme, title: @titulo)
          linhas.each_with_index { |l, i| center(view, top + 2 + i, l, @estilo) }
          center(view, top + h - 2, t(:qualquer_tecla), :sutil)
        end
      end

      # Pergunta sim/não. O bloco recebe true/false.
      class Confirmar < Base
        def initialize(ctx, titulo:, linhas:, sim: nil, nao: nil, &on_answer)
          super(ctx)
          @titulo = titulo
          @linhas = Array(linhas)
          @on_answer = on_answer
          @menu = Menu.new([{ label: nao || t(:nao), value: false }, { label: sim || t(:sim), value: true }])
        end

        def overlay? = true

        def update(events)
          events.each do |e|
            action, value = @menu.handle(e)
            value = false if action == :cancel
            next unless action

            pop
            @on_answer&.call(value)
            break
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          linhas = @linhas.flat_map { |l| Text.wrap(l, 56) }
          h = linhas.size + 7
          top = (view.height - h) / 2
          view.fill(10, top, 60, h)
          Widgets.box(view, 10, top, 60, h, theme, title: @titulo, style: :aviso)
          linhas.each_with_index { |l, i| center(view, top + 2 + i, l) }
          @menu.render(view, 30, top + linhas.size + 3, 20, theme)
        end
      end
    end
  end
end
