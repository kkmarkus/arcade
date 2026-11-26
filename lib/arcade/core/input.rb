# frozen_string_literal: true

require 'io/console'
require_relative 'key_parser'

module Arcade
  module Core
    # Lê teclas sem bloquear e acumula numa fila entre frames.
    #
    # Unix: read_nonblock no console em modo raw.
    # Windows: read_nonblock não funciona no console, então uma thread faz getch
    # e empurra os bytes para uma Queue.
    class Input
      def self.windows? = Gem.win_platform?

      def initialize(io: IO.console, threaded: self.class.windows?)
        @io = io
        @threaded = threaded
        @pending = []
        @resto = ''.b # sequência de escape que chegou pela metade
        @raw_queue = Thread::Queue.new
        start_reader if @threaded
      end

      # Devolve todos os eventos acumulados desde a última chamada.
      # Uma sequência partida entre duas leituras (ex.: "\e" e depois "[B") é juntada;
      # se nada mais chegar, o "\e" pendente vira Esc na leitura seguinte.
      def poll
        lido = read_available
        if lido.empty?
          @pending.concat(KeyParser.parse(@resto))
          @resto = ''.b
        else
          eventos, @resto = KeyParser.parse_partial(@resto + lido.b)
          @pending.concat(eventos)
        end
        events = @pending
        @pending = []
        events
      end

      def close
        @reader&.kill
      end

      private

      def read_available
        return drain_queue if @threaded

        buffer = +''
        loop do
          chunk = @io.read_nonblock(256, exception: false)
          break if chunk.nil? || chunk == :wait_readable

          buffer << chunk
        end
        buffer
      rescue IOError, Errno::EBADF
        ''
      end

      def drain_queue
        buffer = +''
        buffer << @raw_queue.pop until @raw_queue.empty?
        buffer
      end

      def start_reader
        @reader = Thread.new do
          loop do
            ch = @io.getch
            @raw_queue << ch.b if ch
          end
        rescue IOError, Errno::EBADF
          nil
        end
      end
    end
  end
end
