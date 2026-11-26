# frozen_string_literal: true

module Arcade
  module Core
    # Um evento de teclado normalizado.
    # key: :up, :down, :left, :right, :enter, :esc, :backspace, :tab, :interrupt, :char
    # char: o caractere digitado quando key == :char
    Key = Data.define(:key, :char) do
      def self.char(value) = new(key: :char, char: value)
      def self.named(name) = new(key: name, char: nil)

      def char?(value = nil)
        return key == :char if value.nil?

        key == :char && char.casecmp?(value)
      end

      def digit? = char? && char.match?(/\A[0-9]\z/)
      def letter? = char? && char.match?(/\A\p{L}\z/)
      def to_s = key == :char ? char : key.to_s
    end

    # Converte bytes crus do terminal em eventos Key. Sem I/O: totalmente testável.
    module KeyParser
      ESCAPES = {
        "\e[A" => :up, "\e[B" => :down, "\e[C" => :right, "\e[D" => :left,
        "\eOA" => :up, "\eOB" => :down, "\eOC" => :right, "\eOD" => :left,
        "\e[H" => :home, "\e[F" => :end, "\e[3~" => :delete
      }.freeze

      # Códigos de tecla estendida do console do Windows (prefixo 0xE0 ou 0x00).
      WINDOWS = { 'H' => :up, 'P' => :down, 'M' => :right, 'K' => :left, 'G' => :home, 'O' => :end,
                  'S' => :delete }.freeze

      SIMPLE = {
        "\r" => :enter, "\n" => :enter, "\t" => :tab, "\x7F" => :backspace, "\b" => :backspace,
        "\x03" => :interrupt
      }.freeze

      # Início de sequência que ainda pode continuar na próxima leitura ("\e", "\e[", "\e[1;", "\eO", 0xE0).
      INCOMPLETO = /(?:\e(?:\[[0-9;]*|O)?|[\xE0\x00])\z/n

      module_function

      # Separa um final incompleto para ser completado na próxima leitura.
      # Retorna [eventos, resto].
      def parse_partial(data)
        bytes = data.b
        m = bytes.match(INCOMPLETO)
        return [parse(bytes), ''.b] unless m

        [parse(bytes.byteslice(0, m.begin(0))), m[0]]
      end

      def parse(data)
        bytes = data.b
        events = []
        i = 0
        while i < bytes.bytesize
          event, size = parse_one(bytes, i)
          events << event if event
          i += size
        end
        events
      end

      def parse_one(bytes, idx)
        byte = bytes.getbyte(idx)
        return parse_escape(bytes, idx) if byte == 0x1B
        return parse_windows(bytes, idx) if windows_prefix?(bytes, idx)

        single = bytes.byteslice(idx, 1)
        return [Key.named(SIMPLE[single]), 1] if SIMPLE.key?(single)
        return [nil, 1] if byte < 0x20

        parse_utf8(bytes, idx)
      end

      def parse_escape(bytes, idx)
        ESCAPES.each do |seq, name|
          return [Key.named(name), seq.bytesize] if bytes.byteslice(idx, seq.bytesize) == seq.b
        end
        rest = bytes.byteslice(idx + 1, bytes.bytesize)
        # Sequência CSI desconhecida: consome até o byte final para não vazar lixo.
        if (m = rest.match(/\A[\[O][0-9;]*[@-~]/n))
          return [nil, 1 + m[0].bytesize]
        end

        [Key.named(:esc), 1]
      end

      # 0xE0/0x00 seguido de um código conhecido (não confunde com UTF-8 válido).
      def windows_prefix?(bytes, idx)
        [0xE0, 0x00].include?(bytes.getbyte(idx)) && WINDOWS.key?(bytes.byteslice(idx + 1, 1))
      end

      def parse_windows(bytes, idx)
        code = bytes.byteslice(idx + 1, 1)
        name = WINDOWS[code]
        name ? [Key.named(name), 2] : [nil, 2]
      end

      def parse_utf8(bytes, idx)
        byte = bytes.getbyte(idx)
        len = if byte >> 5 == 0b110 then 2
              elsif byte >> 4 == 0b1110 then 3
              elsif byte >> 3 == 0b11110 then 4
              else 1
              end
        chunk = bytes.byteslice(idx, len).dup.force_encoding(Encoding::UTF_8)
        return [nil, 1] unless chunk.valid_encoding?

        [Key.char(chunk), len]
      end
    end
  end
end
