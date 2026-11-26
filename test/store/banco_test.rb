# frozen_string_literal: true

require 'test_helper'

class PinTest < Minitest::Test
  Pin = Arcade::Store::Pin

  def test_hash_com_salt_confere
    reg = Pin.gerar('1234', iteracoes: 1000)
    refute_includes reg.values.join, '1234'
    assert Pin.confere?(reg, '1234')
    refute Pin.confere?(reg, '4321')
    refute Pin.confere?(reg, 'abcd')
  end

  def test_salt_diferente_a_cada_geracao
    refute_equal Pin.gerar('1234', iteracoes: 1000)['hash'], Pin.gerar('1234', iteracoes: 1000)['hash']
  end

  def test_formato_invalido
    assert_raises(ArgumentError) { Pin.gerar('12') }
    assert Pin.confere?(nil, 'qualquer'), 'perfil sem PIN sempre confere'
  end
end

class BancoTest < Minitest::Test
  Banco = Arcade::Store::Banco
  Economy = Arcade::Economy
  INFO = { id: :teste, nome: 'Teste', tipo: :habilidade }.freeze

  def abrir(dir, dia = Date.new(2026, 11, 26)) = Banco.abrir(dir, hoje: -> { dia })

  def test_cria_perfil_e_persiste
    with_tmpdir do |dir|
      b = abrir(dir)
      p = b.criar_perfil('Ana Lú', pin: '1234')
      assert_equal 'ana-lu', p.id
      assert_equal Economy::GEMS_INICIAIS, p.gems
      assert abrir(dir).perfil('ana-lu').confere_pin?('1234')
    end
  end

  def test_nome_duplicado_ou_invalido
    with_tmpdir do |dir|
      b = abrir(dir)
      b.criar_perfil('Ana')
      assert_raises(Banco::NomeInvalidoError) { b.criar_perfil('ana') }
      assert_raises(Banco::NomeInvalidoError) { b.criar_perfil('   ') }
      assert_raises(Banco::NomeInvalidoError) { b.criar_perfil('x' * 17) }
    end
  end

  def test_bonus_diario_uma_vez_por_dia
    with_tmpdir do |dir|
      dia = Date.new(2026, 11, 26)
      b = Banco.abrir(dir, hoje: -> { dia })
      p = b.criar_perfil('Ana')
      assert_equal 0, b.bonus_diario!(p), 'criação já conta como bônus do dia'
      dia += 1
      assert_equal Economy::BONUS_DIARIO, b.bonus_diario!(p)
      assert_equal 0, b.bonus_diario!(p)
      assert_equal Economy::GEMS_INICIAIS + Economy::BONUS_DIARIO, abrir(dir, dia).perfil('ana').gems
    end
  end

  def test_registrar_partida_aplica_streak_e_grava
    with_tmpdir do |dir|
      b = abrir(dir)
      p = b.criar_perfil('Ana')
      ganhos = 5.times.map do
        b.registrar_partida(p, INFO, { gems: 20, pontos: 10, stats: { vitoria: true } }).gems
      end
      assert_equal [20, 25, 30, 35, 40], ganhos
      sexta = b.registrar_partida(p, INFO, { gems: 20, pontos: 10, stats: { vitoria: true } })
      assert_equal 40, sexta.gems
      assert_equal 2.0, sexta.multiplicador
      derrota = b.registrar_partida(p, INFO, { gems: 5, pontos: 1, stats: { vitoria: false } })
      assert_equal 5, derrota.gems
      assert_equal 0, derrota.streak

      recarregado = abrir(dir).perfil('ana')
      assert_equal 0, recarregado.streak
      assert_equal 7, recarregado.stats(:teste)['partidas']
      assert_equal 6, recarregado.stats(:teste)['vitorias']
      assert_equal Economy::GEMS_INICIAIS + 20 + 25 + 30 + 35 + 40 + 40 + 5, recarregado.gems
    end
  end

  def test_limite_diario_de_habilidade
    with_tmpdir do |dir|
      dia = Date.new(2026, 11, 26)
      b = Banco.abrir(dir, hoje: -> { dia })
      p = b.criar_perfil('Ana')
      grande = { gems: Economy::LIMITE_DIARIO_HABILIDADE - 10, pontos: 1, stats: {} }
      b.registrar_partida(p, INFO, grande)
      rec = b.registrar_partida(p, INFO, { gems: 50, pontos: 1, stats: {} })
      assert_equal 10, rec.gems
      assert rec.limitado
      assert_equal 0, b.registrar_partida(p, INFO, { gems: 50, pontos: 1, stats: {} }).gems
      dia += 1
      assert_equal 50, b.registrar_partida(p, INFO, { gems: 50, pontos: 1, stats: {} }).gems, 'limite renova'
    end
  end

  def test_dois_jogadores_nao_ganha_gems_nem_ranking
    with_tmpdir do |dir|
      b = abrir(dir)
      p = b.criar_perfil('Ana')
      rec = b.registrar_partida(p, INFO, { gems: 30, pontos: 99, stats: { vitoria: true } }, modo: :dois_jogadores)
      assert_equal 0, rec.gems
      assert_empty b.ranking(:teste)
      assert_equal 0, b.perfil('ana').streak
    end
  end

  def test_aposta_nao_usa_streak_nem_limite_e_nao_deixa_saldo_negativo
    with_tmpdir do |dir|
      b = abrir(dir)
      p = b.criar_perfil('Ana')
      aposta = { id: :aposta, nome: 'Aposta', tipo: :aposta }
      rec = b.registrar_partida(p, aposta, { gems: 1000, pontos: 0, stats: { vitoria: true } })
      assert_equal 1000, rec.gems
      assert_equal 1.0, rec.multiplicador
      assert_raises(Banco::SaldoInsuficienteError) do
        b.registrar_partida(b.perfil('ana'), aposta, { gems: -100_000, pontos: 0, stats: {} })
      end
    end
  end
end

class RankingTest < Minitest::Test
  Ranking = Arcade::Store::Ranking

  def dados = Arcade::Store::Migracoes.novo

  def test_ordena_e_guarda_so_o_melhor_de_cada_perfil
    d = dados
    Ranking.registrar(d, jogo: :snake, perfil_id: 'a', nome: 'A', pontos: 10)
    Ranking.registrar(d, jogo: :snake, perfil_id: 'b', nome: 'B', pontos: 30)
    Ranking.registrar(d, jogo: :snake, perfil_id: 'a', nome: 'A', pontos: 20)
    refute Ranking.registrar(d, jogo: :snake, perfil_id: 'a', nome: 'A', pontos: 5)
    assert_equal([%w[b 30], %w[a 20]], Ranking.top(d, :snake).map { |e| [e['perfil'], e['pontos'].to_s] })
    assert_equal 2, Ranking.posicao(d, :snake, 'a')
  end

  def test_empate_mantem_quem_chegou_primeiro
    d = dados
    Ranking.registrar(d, jogo: :x, perfil_id: 'a', nome: 'A', pontos: 10)
    Ranking.registrar(d, jogo: :x, perfil_id: 'b', nome: 'B', pontos: 10)
    assert_equal(%w[a b], Ranking.top(d, :x).map { |e| e['perfil'] })
  end

  def test_limite_de_tamanho
    d = dados
    15.times { |i| Ranking.registrar(d, jogo: :x, perfil_id: "p#{i}", nome: "P#{i}", pontos: i + 1) }
    top = Ranking.top(d, :x)
    assert_equal Ranking::TAMANHO, top.size
    assert_equal 15, top.first['pontos']
    refute Ranking.registrar(d, jogo: :x, perfil_id: 'fraco', nome: 'F', pontos: 1)
  end

  def test_dois_jogadores_e_zero_pontos_nao_contam
    d = dados
    refute Ranking.registrar(d, jogo: :x, perfil_id: 'a', nome: 'A', pontos: 50, modo: :dois_jogadores)
    refute Ranking.registrar(d, jogo: :x, perfil_id: 'a', nome: 'A', pontos: 0)
    assert_empty Ranking.top(d, :x)
  end

  def test_abas_por_jogo_sao_independentes
    d = dados
    Ranking.registrar(d, jogo: :snake, perfil_id: 'a', nome: 'A', pontos: 5)
    Ranking.registrar(d, jogo: :termo, perfil_id: 'b', nome: 'B', pontos: 7)
    assert_equal(['a'], Ranking.top(d, :snake).map { |e| e['perfil'] })
    assert_equal(['b'], Ranking.top(d, :termo).map { |e| e['perfil'] })
  end
end

class EconomyStreakTest < Minitest::Test
  def test_tabela_de_streak
    m = (0..7).map { |s| Arcade::Economy.multiplicador_streak(s) }
    assert_equal [1.0, 1.0, 1.25, 1.5, 1.75, 2.0, 2.0, 2.0], m
  end
end
