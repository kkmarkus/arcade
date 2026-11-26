# frozen_string_literal: true

require_relative 'base'
require_relative 'dialogs'
require_relative '../animation'
require_relative '../../store/pin'

module Arcade
  module UI
    module Screens
      # Logo original do arcade (3 linhas em blocos).
      LOGO = [
        '▄▀▀▄ █▀▀▄ ▄▀▀▀ ▄▀▀▄ █▀▀▄ █▀▀▀',
        '█▄▄█ █▄▄▀ █    █▄▄█ █  █ █▄▄ ',
        '█  █ █  █ ▀▄▄▄ █  █ █▄▄▀ █▄▄▄'
      ].freeze

      # Tela inicial: escolher perfil, criar perfil ou sair.
      class Login < Base
        def initialize(ctx)
          super
          @anim = Animation.new(ctx.ticks_for(0.8))
          @avisos = ctx.banco.avisos.dup
          ctx.banco.avisos.clear
          build_menu
        end

        def resumed
          super
          ctx.perfil = nil
          build_menu
        end

        def update(events)
          mostrar_avisos if @avisos.any?
          unless @anim.done?
            @anim.skip! if any_key?(events)
            @anim.update
            invalidate!
            return
          end
          events.each { |e| handle(e) }
          invalidate! unless events.empty?
        end

        def draw(view)
          reveal = @anim.reveal(LOGO.first.length)
          LOGO.each_with_index do |line, i|
            center(view, 2 + i, line[0, reveal].ljust(line.length), :titulo)
          end
          center(view, 6, t(:subtitulo), :sutil)
          return unless @anim.done?

          center(view, 8, t(:quem_joga), :destaque)
          @menu.render(view, 24, 10, 32, theme)
          footer(view, [['↑↓', t(:navegar)], ['Enter', t(:escolher)], ['Esc', t(:sair)]])
        end

        # Entra no perfil: aplica bônus diário e abre o menu principal.
        def self.entrar(ctx, manager, perfil)
          ctx.perfil = perfil
          bonus = ctx.banco.bonus_diario!(perfil)
          menu = MenuPrincipal.new(ctx)
          manager.push(menu)
          return unless bonus.positive?

          ctx.bell
          manager.push(Mensagem.new(ctx, titulo: t_static(ctx, :bonus_titulo),
                                         linhas: [t_static(ctx, :bonus_texto, gems: bonus)], estilo: :gema))
        end

        def self.t_static(ctx, key, **vars) = ctx.i18n.t(key, **vars)

        private

        def build_menu
          items = ctx.banco.perfis.first(8).map do |p|
            { label: "#{p.nome}#{' 🔒' if p.tem_pin?}  · 💎 #{p.gems}", value: [:perfil, p.id] }
          end
          items << { label: "＋ #{t(:novo_perfil)}", value: [:novo] }
          items << { label: t(:sair), value: [:sair] }
          @menu = Menu.new(items)
        end

        def handle(event)
          action, value = @menu.handle(event)
          case action
          when :cancel then manager.clear
          when :select then escolher(value)
          end
        end

        def escolher(value)
          kind, id = value
          case kind
          when :sair then manager.clear
          when :novo then push(NovoPerfil.new(ctx))
          when :perfil
            perfil = ctx.banco.perfil(id)
            perfil.tem_pin? ? push(PedirPin.new(ctx, perfil)) : Login.entrar(ctx, manager, perfil)
          end
        end

        def mostrar_avisos
          linhas = @avisos.map { |a| t(:"aviso_#{a}") }
          @avisos.clear
          push(Mensagem.new(ctx, titulo: t(:atencao), linhas: linhas, estilo: :aviso))
        end
      end

      # Pede o PIN de 4 dígitos (até 3 tentativas).
      class PedirPin < Base
        TENTATIVAS = 3

        def initialize(ctx, perfil)
          super(ctx)
          @perfil = perfil
          @campo = TextField.new(max: 4, filter: /\A[0-9]\z/, mask: '●')
          @erros = 0
          @erro = nil
        end

        def update(events)
          events.each do |e|
            case @campo.handle(e)
            when :cancel then return pop
            when :submit then conferir
            end
            conferir if @campo.value.length == 4
            break if manager.current != self
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          header(view, t(:entrar))
          center(view, 7, t(:pin_de, nome: @perfil.nome), :destaque)
          Widgets.box(view, 32, 9, 16, 3, theme)
          view.write(36, 10, @campo.display.ljust(4, '_'), theme[:destaque])
          center(view, 13, @erro, :erro) if @erro
          footer(view, [['0-9', t(:digitar)], ['Esc', t(:voltar)]])
        end

        private

        def conferir
          if @perfil.confere_pin?(@campo.value)
            manager.pop
            Login.entrar(ctx, manager, @perfil)
          else
            @erros += 1
            @campo.clear
            ctx.bell
            @erro = t(:pin_errado, restantes: TENTATIVAS - @erros)
            pop if @erros >= TENTATIVAS
          end
        end
      end

      # Criação de perfil: nome -> PIN opcional -> confirmação do PIN.
      class NovoPerfil < Base
        def initialize(ctx)
          super
          @etapa = :nome
          @campo = TextField.new(max: Store::Banco::NOME_MAX, filter: /\A[\p{L}\p{N} _-]\z/)
          @erro = nil
        end

        def update(events)
          events.each do |e|
            send(:"etapa_#{@etapa}", e)
            break if manager.current != self
          end
          invalidate! unless events.empty?
        end

        def draw(view)
          header(view, t(:novo_perfil))
          case @etapa
          when :nome
            center(view, 7, t(:qual_nome), :destaque)
            Widgets.box(view, 24, 9, 32, 3, theme)
            @campo.render(view, 26, 10, 28, theme)
            center(view, 13, t(:nome_regras), :sutil)
          when :quer_pin
            center(view, 7, t(:quer_pin, nome: @nome), :destaque)
            center(view, 8, t(:pin_aviso), :sutil)
            @menu.render(view, 26, 10, 28, theme)
          when :pin1, :pin2
            center(view, 7, @etapa == :pin1 ? t(:digite_pin) : t(:confirme_pin), :destaque)
            Widgets.box(view, 32, 9, 16, 3, theme)
            view.write(36, 10, @campo.display.ljust(4, '_'), theme[:destaque])
          end
          center(view, 15, @erro, :erro) if @erro
          footer(view, [['Enter', t(:confirmar)], ['Esc', t(:voltar)]])
        end

        private

        def etapa_nome(e)
          case @campo.handle(e)
          when :cancel then pop
          when :submit then validar_nome
          end
        end

        def validar_nome
          nome = @campo.value.strip
          id = Store::Migracoes.slug(nome)
          @erro = if nome.empty? || id.empty? then t(:nome_invalido)
                  elsif ctx.banco.perfil(id) then t(:nome_existe)
                  end
          return if @erro

          @nome = nome
          @etapa = :quer_pin
          @menu = Menu.new([{ label: t(:sem_pin), value: false }, { label: t(:definir_pin), value: true }])
        end

        def etapa_quer_pin(e)
          action, value = @menu.handle(e)
          case action
          when :cancel then @etapa = :nome
          when :select
            value ? iniciar_pin : criar(nil)
          end
        end

        def iniciar_pin
          @etapa = :pin1
          @campo = pin_field
        end

        def pin_field = TextField.new(max: 4, filter: /\A[0-9]\z/, mask: '●')

        def etapa_pin1(e)
          return @etapa = :quer_pin if @campo.handle(e) == :cancel
          return unless @campo.value.length == 4

          @pin = @campo.value
          @campo = pin_field
          @etapa = :pin2
          @erro = nil
        end

        def etapa_pin2(e)
          return iniciar_pin if @campo.handle(e) == :cancel
          return unless @campo.value.length == 4

          if @campo.value == @pin
            criar(@pin)
          else
            @erro = t(:pins_diferentes)
            iniciar_pin
          end
        end

        def criar(pin)
          perfil = ctx.banco.criar_perfil(@nome, pin: pin)
          manager.pop
          Login.entrar(ctx, manager, perfil)
        rescue Store::Banco::NomeInvalidoError => e
          @erro = t(e.message.to_sym)
          @etapa = :nome
          @campo = TextField.new(max: Store::Banco::NOME_MAX, value: @nome.to_s)
        end
      end
    end
  end
end
