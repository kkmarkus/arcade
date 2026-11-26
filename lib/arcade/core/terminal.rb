# frozen_string_literal: true

require 'io/console'

module Arcade
  module Core
    # Controla o terminal: tela alternativa, cursor, modo raw e restauração garantida.
    # Não usa stty nem system('clear').
    class Terminal
      ENTER = "\e[?1049h\e[?25l\e[?7l\e[2J\e[H"
      LEAVE = "\e[0m\e[?7h\e[?25h\e[?1049l"
      MIN_COLS = 80
      MIN_ROWS = 24

      attr_reader :out, :console

      def initialize(out: $stdout, console: IO.console)
        @out = out
        @console = console
        @open = false
      end

      # Executa o bloco com o terminal preparado; sempre restaura ao sair,
      # inclusive em exceção e Ctrl+C.
      def session
        previous_int = trap('INT') { raise Interrupt }
        open
        if @console.respond_to?(:raw)
          @console.raw(intr: false) { yield self }
        else
          yield self
        end
      ensure
        close
        trap('INT', previous_int || 'DEFAULT')
      end

      def open
        return if @open

        @open = true
        @out.write(ENTER)
        @out.flush
      end

      def close
        return unless @open

        @open = false
        @out.write(LEAVE)
        @out.flush
      end

      def size
        rows, cols = @console&.winsize
        rows && cols && rows.positive? ? [cols, rows] : [MIN_COLS, MIN_ROWS]
      rescue StandardError
        [MIN_COLS, MIN_ROWS]
      end

      def bell = @out.write("\a")
    end
  end
end
