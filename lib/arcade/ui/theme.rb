# frozen_string_literal: true

module Arcade
  module UI
    # Tema único do arcade. Paleta truecolor com fallback para 16 cores,
    # e sem cores quando NO_COLOR está definido (https://no-color.org).
    class Theme
      MODES = %i[truecolor ansi16 none].freeze

      # nome => [rgb truecolor, código ANSI 16 cores de frente (fundo = +10)]
      PALETTE = {
        texto: [[226, 228, 240], 37],
        sutil: [[120, 124, 150], 90],
        titulo: [[255, 196, 72], 93],
        destaque: [[120, 214, 255], 96],
        ok: [[96, 220, 140], 92],
        erro: [[255, 96, 110], 91],
        aviso: [[255, 170, 60], 33],
        gema: [[190, 140, 255], 95],
        borda: [[92, 98, 140], 34],
        verde: [[74, 170, 90], 32],
        amarelo: [[214, 176, 40], 33],
        cinza: [[70, 72, 86], 90],
        fundo_sel: [[255, 196, 72], 33],
        texto_sel: [[24, 22, 34], 30]
      }.freeze

      # Estilos compostos: nome => [cor de frente, cor de fundo, atributos]
      STYLES = {
        texto: [:texto, nil, []],
        sutil: [:sutil, nil, []],
        titulo: [:titulo, nil, [:bold]],
        destaque: [:destaque, nil, [:bold]],
        ok: [:ok, nil, [:bold]],
        erro: [:erro, nil, [:bold]],
        aviso: [:aviso, nil, []],
        gema: [:gema, nil, [:bold]],
        borda: [:borda, nil, []],
        selecionado: [:texto_sel, :fundo_sel, [:bold]],
        tecla: [:destaque, nil, []],
        corpo: [:verde, nil, []],
        bloco_verde: [:texto_sel, :verde, [:bold]],
        bloco_amarelo: [:texto_sel, :amarelo, [:bold]],
        bloco_cinza: [:texto, :cinza, [:bold]]
      }.freeze

      ATTRS = { bold: 1, dim: 2, reverse: 7, underline: 4 }.freeze

      attr_reader :mode

      def self.detect(env = ENV, setting = 'auto')
        return :none if env.key?('NO_COLOR') && !env['NO_COLOR'].to_s.empty?

        case setting.to_s
        when 'truecolor' then :truecolor
        when '16' then :ansi16
        when 'nenhuma' then :none
        else
          env['COLORTERM'].to_s.match?(/truecolor|24bit/i) || env['WT_SESSION'] ? :truecolor : :ansi16
        end
      end

      def initialize(mode = Theme.detect)
        @mode = mode
        @cache = {}
      end

      # Sequência SGR do estilo (string vazia quando sem cor, exceto atributos de seleção).
      def [](name)
        @cache[name] ||= build(name)
      end

      def available?(name) = STYLES.key?(name)

      private

      def build(name)
        fg, bg, attrs = STYLES.fetch(name) { STYLES[:texto] }
        codes = attrs.map { |a| ATTRS[a] }
        if @mode == :none
          # Sem cor: mantém só o necessário para enxergar a seleção.
          codes = [7] if bg
          return codes.empty? ? '' : "\e[#{codes.join(';')}m"
        end
        codes << color(fg, false) if fg
        codes << color(bg, true) if bg
        "\e[#{codes.join(';')}m"
      end

      def color(name, background)
        rgb, ansi = PALETTE.fetch(name)
        if @mode == :truecolor
          "#{background ? 48 : 38};2;#{rgb.join(';')}"
        else
          (background ? ansi + 10 : ansi).to_s
        end
      end
    end
  end
end
