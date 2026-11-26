# frozen_string_literal: true

module Arcade
  module Store
    # Ranking por jogo: guarda o melhor resultado de cada perfil, ordenado por pontos.
    # Partidas no modo 2 jogadores não contam.
    module Ranking
      TAMANHO = 10
      MODOS_EXCLUIDOS = %w[dois_jogadores].freeze

      module_function

      # Retorna true se a entrada entrou (ou melhorou) no ranking.
      def registrar(dados, jogo:, perfil_id:, nome:, pontos:, modo: :solo, data: nil)
        return false if MODOS_EXCLUIDOS.include?(modo.to_s)
        return false unless pontos.is_a?(Integer) && pontos.positive?

        lista = (dados['ranking'][jogo.to_s] ||= [])
        atual = lista.find { |e| e['perfil'] == perfil_id }
        return false if atual && atual['pontos'] >= pontos

        lista.delete(atual) if atual
        lista << { 'perfil' => perfil_id, 'nome' => nome, 'pontos' => pontos, 'data' => data&.to_s }
        # Empate: quem chegou primeiro fica na frente (sort_by é estável com o índice).
        lista.replace(lista.each_with_index.sort_by { |e, i| [-e['pontos'], i] }.map(&:first).first(TAMANHO))
        lista.any? { |e| e['perfil'] == perfil_id }
      end

      def top(dados, jogo, n = TAMANHO) = (dados['ranking'][jogo.to_s] || []).first(n)

      def posicao(dados, jogo, perfil_id)
        idx = (dados['ranking'][jogo.to_s] || []).index { |e| e['perfil'] == perfil_id }
        idx && (idx + 1)
      end

      def remover_perfil(dados, perfil_id)
        dados['ranking'].each_value { |lista| lista.reject! { |e| e['perfil'] == perfil_id } }
      end
    end
  end
end
