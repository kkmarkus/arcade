# frozen_string_literal: true

module Arcade
  module Store
    # Versões do formato do arquivo e migrações encadeadas (v1 -> v2 -> ...).
    #
    # v1 (formato inicial, lista simples):
    #   { "version": 1, "jogadores": [ { "nome": "Ana", "gems": 300, "recordes": { "snake": 40 } } ] }
    # v2 (atual): perfis indexados por id, configurações, ranking por jogo.
    module Migracoes
      VERSAO_ATUAL = 2

      class VersaoFuturaError < StandardError; end

      CONFIG_PADRAO = {
        'velocidade' => 'normal',
        'cores' => 'auto',
        'som' => true,
        'idioma' => 'pt-BR'
      }.freeze

      MIGRACOES = {
        1 => lambda do |dados|
          perfis = {}
          ranking = Hash.new { |h, k| h[k] = [] }
          Array(dados['jogadores']).each do |j|
            id = Migracoes.slug(j['nome'].to_s)
            next if id.empty? || perfis.key?(id)

            perfis[id] = Migracoes.perfil_base(j['nome'].to_s, gems: j['gems'].to_i)
            (j['recordes'] || {}).each do |jogo, pontos|
              perfis[id]['stats'][jogo] = { 'partidas' => 0, 'vitorias' => 0, 'melhor' => pontos.to_i,
                                            'pontos_total' => 0, 'gems' => 0 }
              ranking[jogo] << { 'perfil' => id, 'nome' => j['nome'].to_s, 'pontos' => pontos.to_i, 'data' => nil }
            end
          end
          ranking.each_value { |lista| lista.sort_by! { |e| -e['pontos'] } }
          { 'version' => 2, 'config' => CONFIG_PADRAO.dup, 'perfis' => perfis, 'ranking' => ranking.to_h }
        end
      }.freeze

      module_function

      def novo
        { 'version' => VERSAO_ATUAL, 'config' => CONFIG_PADRAO.dup, 'perfis' => {}, 'ranking' => {} }
      end

      # Aplica as migrações necessárias e devolve [dados, migrou?].
      def migrar(dados)
        versao = (dados['version'] || 1).to_i
        raise VersaoFuturaError, "versão #{versao} é mais nova que #{VERSAO_ATUAL}" if versao > VERSAO_ATUAL

        migrou = false
        while versao < VERSAO_ATUAL
          dados = MIGRACOES.fetch(versao).call(dados)
          versao = dados['version']
          migrou = true
        end
        [completar(dados), migrou]
      end

      # Garante chaves obrigatórias (arquivos editados à mão podem não ter).
      def completar(dados)
        dados['config'] = CONFIG_PADRAO.merge(dados['config'] || {})
        dados['perfis'] ||= {}
        dados['ranking'] ||= {}
        dados
      end

      def perfil_base(nome, gems:, hoje: nil)
        {
          'nome' => nome, 'gems' => gems, 'pin' => nil, 'criado_em' => hoje,
          'ultimo_bonus' => nil, 'streak' => 0,
          'habilidade_hoje' => { 'data' => nil, 'gems' => 0 },
          'stats' => {}
        }
      end

      def slug(nome)
        nome.unicode_normalize(:nfd).gsub(/\p{Mn}/, '').downcase.gsub(/[^a-z0-9]+/, '-').gsub(/\A-|-\z/, '')
      end
    end
  end
end
