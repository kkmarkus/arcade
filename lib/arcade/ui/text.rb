# frozen_string_literal: true

require 'unicode/display_width'

module Arcade
  module UI
    # Utilidades de largura visível (emojis = 2 colunas, acentos = 1).
    module Text
      module_function

      def width(str) = Unicode::DisplayWidth.of(str.to_s, emoji: true)

      def grapheme_width(g)
        w = Unicode::DisplayWidth.of(g, emoji: true)
        w.clamp(0, 2)
      end

      # Corta para caber em `max` colunas (sem quebrar emoji ao meio).
      def truncate(str, max, ellipsis: '…')
        return str if width(str) <= max

        out = +''
        used = 0
        limit = max - width(ellipsis)
        str.each_grapheme_cluster do |g|
          w = grapheme_width(g)
          break if used + w > limit

          out << g
          used += w
        end
        out << ellipsis
      end

      def ljust(str, size) = str + (' ' * [size - width(str), 0].max)
      def rjust(str, size) = (' ' * [size - width(str), 0].max) + str

      def center(str, size)
        free = [size - width(str), 0].max
        (' ' * (free / 2)) + str + (' ' * (free - (free / 2)))
      end

      # Remove acentos e passa para maiúsculas: "ação" -> "ACAO".
      def normalize(str)
        str.unicode_normalize(:nfd).gsub(/\p{Mn}/, '').upcase
      end

      def wrap(str, max)
        lines = []
        str.split("\n").each do |paragraph|
          line = +''
          paragraph.split.each do |word|
            candidate = line.empty? ? word : "#{line} #{word}"
            if width(candidate) > max && !line.empty?
              lines << line
              line = word.dup
            else
              line = candidate
            end
          end
          lines << line
        end
        lines
      end
    end
  end
end
