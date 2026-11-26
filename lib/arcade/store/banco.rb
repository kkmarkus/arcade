# frozen_string_literal: true

require 'date'
require_relative 'persistencia'
require_relative 'migracoes'
require_relative 'pin'
require_relative 'ranking'
require_relative '../economy'

module Arcade
  module Store
    # Visão de um perfil dentro dos dados.
    class Perfil
      attr_reader :id

      def initialize(id, hash)
        @id = id
        @h = hash
      end

      def nome = @h['nome']
      def gems = @h['gems'].to_i
      def streak = @h['streak'].to_i
      def tem_pin? = !@h['pin'].nil?
      def confere_pin?(pin) = Pin.confere?(@h['pin'], pin)
      def ultimo_bonus = @h['ultimo_bonus']
      def raw = @h

      def stats(jogo) = @h['stats'][jogo.to_s] || stats_vazias
      def todas_stats = @h['stats']

      def ganho_habilidade_em(data)
        reg = @h['habilidade_hoje'] || {}
        reg['data'] == data.to_s ? reg['gems'].to_i : 0
      end

      def stats_vazias = { 'partidas' => 0, 'vitorias' => 0, 'melhor' => 0, 'pontos_total' => 0, 'gems' => 0 }
    end

    # Fachada sobre os dados persistidos. Grava ao fim de cada partida/aposta
    # e em ações explícitas (criar perfil, mudar config) — não a cada tecla.
    class Banco
      class NomeInvalidoError < StandardError; end
      class SaldoInsuficienteError < StandardError; end

      NOME_MAX = 16

      attr_reader :dados, :avisos, :persistencia

      def self.abrir(dir, hoje: -> { Date.today })
        persistencia = Persistencia.new(dir)
        carga = persistencia.carregar
        new(persistencia, carga.dados, carga.avisos, hoje: hoje)
      end

      def initialize(persistencia, dados, avisos = [], hoje: -> { Date.today })
        @persistencia = persistencia
        @dados = dados
        @avisos = avisos
        @hoje = hoje
      end

      def hoje = @hoje.call
      def config = @dados['config']

      def perfis
        @dados['perfis'].map { |id, h| Perfil.new(id, h) }.sort_by { |p| p.nome.downcase }
      end

      def perfil(id)
        h = @dados['perfis'][id]
        h && Perfil.new(id, h)
      end

      def criar_perfil(nome, pin: nil)
        nome = nome.to_s.strip
        raise NomeInvalidoError, :nome_vazio if nome.empty?
        raise NomeInvalidoError, :nome_longo if nome.length > NOME_MAX

        id = Migracoes.slug(nome)
        raise NomeInvalidoError, :nome_invalido if id.empty?
        raise NomeInvalidoError, :nome_existe if @dados['perfis'].key?(id)

        h = Migracoes.perfil_base(nome, gems: Economy::GEMS_INICIAIS, hoje: hoje.to_s)
        h['pin'] = Pin.gerar(pin) if pin
        h['ultimo_bonus'] = hoje.to_s # o saldo inicial já vale como bônus do dia
        @dados['perfis'][id] = h
        salvar
        Perfil.new(id, h)
      end

      def definir_pin(perfil, pin)
        perfil.raw['pin'] = pin ? Pin.gerar(pin) : nil
        salvar
      end

      # Concede o bônus diário uma vez por data. Retorna o valor concedido (0 se já recebeu).
      def bonus_diario!(perfil)
        return 0 if perfil.ultimo_bonus == hoje.to_s

        perfil.raw['ultimo_bonus'] = hoje.to_s
        perfil.raw['gems'] = perfil.gems + Economy::BONUS_DIARIO
        salvar
        Economy::BONUS_DIARIO
      end

      # Desconta a aposta e grava imediatamente (antes de revelar o resultado).
      def apostar!(perfil, valor)
        raise ArgumentError, 'aposta inválida' unless valor.is_a?(Integer) && valor.positive?
        raise SaldoInsuficienteError, 'saldo insuficiente' if valor > perfil.gems

        perfil.raw['gems'] = perfil.gems - valor
        salvar
        valor
      end

      # Calcula (uma vez) e aplica a recompensa de uma partida. Devolve a Recompensa.
      def registrar_partida(perfil, info, resultado, modo: :solo)
        recompensa = Economy.liquidar(info: info, resultado: resultado, modo: modo,
                                      streak: perfil.streak, ganho_hoje: perfil.ganho_habilidade_em(hoje))
        aplicar(perfil, info, recompensa)
        salvar
        recompensa
      end

      def atualizar_config(chave, valor)
        config[chave.to_s] = valor
        salvar
      end

      def ranking(jogo, n = Ranking::TAMANHO) = Ranking.top(@dados, jogo, n)

      def salvar = @persistencia.gravar(@dados)

      private

      def aplicar(perfil, info, rec)
        h = perfil.raw
        novo_saldo = perfil.gems + rec.gems
        raise SaldoInsuficienteError, 'saldo ficaria negativo' if novo_saldo.negative?

        h['gems'] = novo_saldo
        if rec.tipo == :habilidade && rec.modo.to_s != 'dois_jogadores'
          h['streak'] = rec.streak
          h['habilidade_hoje'] = { 'data' => hoje.to_s, 'gems' => perfil.ganho_habilidade_em(hoje) + rec.gems }
        end
        atualizar_stats(h, info[:id].to_s, rec)
        Ranking.registrar(@dados, jogo: info[:id], perfil_id: perfil.id, nome: perfil.nome,
                                  pontos: rec.pontos, modo: rec.modo, data: hoje)
      end

      def atualizar_stats(h, jogo, rec)
        s = (h['stats'][jogo] ||= Perfil.new(nil, h).stats_vazias)
        s['partidas'] += 1
        s['vitorias'] += 1 if rec.vitoria
        s['melhor'] = [s['melhor'], rec.pontos].max
        s['pontos_total'] += rec.pontos
        # Em apostas, rec.gems é o retorno bruto: a estatística guarda o saldo líquido.
        s['gems'] += rec.gems - rec.stats[:aposta].to_i
        (rec.stats[:extras] || {}).each { |k, v| s[k.to_s] = s[k.to_s].to_i + v.to_i }
      end
    end
  end
end
