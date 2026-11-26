# frozen_string_literal: true

require 'test_helper'

class CacaNiquelRegrasTest < Minitest::Test
  E = Arcade::Economy

  def test_regras_da_tabela
    assert_equal 800, E.caca_niquel_retorno(%i[diamante diamante diamante], 10)
    assert_equal 1000, E.caca_niquel_retorno(%i[cereja cereja cereja], 100)
    assert_equal 100, E.caca_niquel_retorno(%i[cereja uva cereja], 50), 'duas cerejas em qualquer posição'
    assert_equal 0, E.caca_niquel_retorno(%i[cereja uva limao], 50), 'uma cereja não paga'
    assert_equal 0, E.caca_niquel_retorno(%i[sino sino uva], 10)
  end

  def test_rtp_exato_dentro_da_faixa
    rtp = E.caca_niquel_rtp_exato
    assert_equal Rational(6230, 6561), rtp
    assert_operator rtp, :>=, Rational(90, 100)
    assert_operator rtp, :<=, Rational(97, 100)
  end

  def test_sorteio_deterministico_com_seed
    assert_equal E.caca_niquel_sortear(Random.new(4)), E.caca_niquel_sortear(Random.new(4))
  end
end

class CacaNiquelJogoTest < Minitest::Test
  Jogo = Arcade::Games::CacaNiquel::Jogo

  def preparar(dir, gems: nil)
    ctx = build_ctx(dir)
    ctx.perfil = ctx.banco.criar_perfil('Ana')
    ctx.perfil.raw['gems'] = gems if gems
    sessao = Arcade::Core::SessaoAposta.new(ctx, Jogo.info)
    [ctx, sessao, Jogo.new(ctx: ctx, sessao: sessao, rng: Random.new(11))]
  end

  def test_giro_desconta_aposta_e_liquida_uma_vez_antes_da_animacao
    with_tmpdir do |dir|
      ctx, sessao, jogo = preparar(dir)
      antes = ctx.perfil_atual.gems
      jogo.update(keys(:right, :enter)) # aposta 50 e gira
      assert_equal :girando, jogo.estado
      esperado = Arcade::Economy.caca_niquel_retorno(jogo.rolos, 50)
      assert_equal antes - 50 + esperado, Arcade::Store::Banco.abrir(dir).perfil('ana').gems, 'gravado já no giro'
      assert_equal 1, sessao.rodadas
      200.times { jogo.update([]) }
      assert_equal :pronto, jogo.estado
      assert_equal 1, sessao.rodadas, 'o fim da animação não liquida de novo'
    end
  end

  def test_tela_de_pagamentos_le_a_mesma_tabela
    with_tmpdir do |dir|
      _ctx, _sessao, jogo = preparar(dir)
      canvas = Arcade::UI::Canvas.new(80, 24)
      jogo.render(canvas)
      tela = canvas.plain_lines.join("\n")
      Arcade::Economy::PAGAMENTOS_CACA_NIQUEL.each { |r| assert_includes tela, "x#{r[:mult]}" }
      assert_includes tela, 'Retorno médio: 94,96%'
    end
  end

  def test_saldo_insuficiente_nao_gira
    with_tmpdir do |dir|
      _ctx, sessao, jogo = preparar(dir, gems: 30)
      jogo.update(keys(:right, :enter)) # tenta 50
      assert_equal :pronto, jogo.estado
      assert_equal 0, sessao.rodadas
    end
  end

  def test_menu_bloqueia_entrada_sem_saldo_minimo
    with_tmpdir do |dir|
      ctx, = preparar(dir, gems: 5)
      cena = Arcade::UI::Screens::Partida.preparar(ctx, Jogo)
      assert_kind_of Arcade::UI::Screens::Mensagem, cena
    end
  end
end
