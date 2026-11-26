# frozen_string_literal: true

require_relative '../ui/text'

module Arcade
  module Games
    # Banco de palavras compartilhado (data/palavras.txt), formato "palavra;categoria".
    # Categoria "-" = só aceita como tentativa, nunca sorteada.
    class Palavras
      Entrada = Data.define(:palavra, :normal, :categoria) do
        def sorteavel? = categoria != '-'
      end

      CAMINHO_PADRAO = File.expand_path('../../../data/palavras.txt', __dir__)

      def self.padrao = (@padrao ||= carregar(CAMINHO_PADRAO))

      def self.carregar(caminho) = new(File.readlines(caminho, encoding: 'UTF-8'))

      def self.normalizar(texto) = UI::Text.normalize(texto.to_s.strip)

      attr_reader :entradas

      def initialize(linhas)
        vistas = {}
        @entradas = linhas.filter_map do |linha|
          linha = linha.strip
          next if linha.empty? || linha.start_with?('#')

          palavra, categoria = linha.split(';', 2).map(&:strip)
          next if palavra.nil? || categoria.nil? || categoria.empty?

          normal = self.class.normalizar(palavra)
          next unless normal.match?(/\A[A-Z]+\z/) && !vistas.key?(normal)

          vistas[normal] = true
          Entrada.new(palavra: palavra, normal: normal, categoria: categoria)
        end.freeze
        @por_normal = @entradas.to_h { |e| [e.normal, e] }
      end

      def existe?(texto) = @por_normal.key?(self.class.normalizar(texto))
      def buscar(texto) = @por_normal[self.class.normalizar(texto)]

      def com_tamanho(n) = @entradas.select { |e| e.normal.length == n }

      def sorteaveis(tamanho: nil)
        @entradas.select { |e| e.sorteavel? && (tamanho.nil? || e.normal.length == tamanho) }
      end

      def sortear(rng, tamanho: nil)
        lista = sorteaveis(tamanho: tamanho)
        lista[rng.rand(lista.size)]
      end
    end
  end
end
