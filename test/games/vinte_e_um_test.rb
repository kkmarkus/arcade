# frozen_string_literal: true

require 'test_helper'

module VinteEUmHelpers
  V = Arcade::Games::VinteEUm

  # Baralho com ordem fixa: distribui jogador, dealer, jogador, dealer, depois o resto em ordem.
  class BaralhoFixo
    def initialize(valores) = @cartas = valores.map { |v| V::Carta.new(valor: v, naipe: '♠') }
    def comprar = @cartas.shift
  end

  def mao(*valores) = V::Mao.new(valores.map { |v| V::Carta.new(valor: v, naipe: '♥') })
  NOVA_RODADA = V::Rodada.method(:new) # original, para usar dentro dos stubs

  def rodada(*valores, aposta: 10) = NOVA_RODADA.call(aposta: aposta, rng: nil, baralho: BaralhoFixo.new(valores))
end

class VinteEUmRegrasTest < Minitest::Test
  include VinteEUmHelpers

  def test_baralho_real_de_52_cartas_unicas
    cartas = V::Baralho.completo
    assert_equal 52, cartas.size
    assert_equal 52, cartas.uniq.size
    assert_equal(4, cartas.count { |c| c.valor == 'A' })
    b = V::Baralho.new(Random.new(1))
    tiradas = Array.new(52) { b.comprar }
    assert_equal cartas.sort_by(&:to_s), tiradas.sort_by(&:to_s), 'embaralha, não sorteia números'
    assert_nil b.comprar
  end

  def test_embaralhamento_deterministico_com_seed
    a = V::Baralho.new(Random.new(5))
    b = V::Baralho.new(Random.new(5))
    assert_equal Array.new(10) { a.comprar }, Array.new(10) { b.comprar }
  end

  def test_as_vale_um_ou_onze
    assert_equal 21, mao('A', 'K').total
    assert mao('A', 'K').blackjack?
    assert_equal 21, mao('A', 'A', '9').total
    assert_equal 16, mao('A', '5', 'K').total
    refute mao('A', '5', 'K').macia?
    assert mao('A', '6').macia?
    assert_equal 12, mao('A', 'A').total
    refute mao('7', '7', '7').blackjack?
  end

  def test_dealer_para_em_17_inclusive_macio
    r = rodada('10', '10', '8', '6', 'A', '5') # jogador 18; dealer 10+6, compra A => 17 macio e para
    r.parar!
    assert_equal 17, r.dealer.total
    assert_equal 3, r.dealer.cartas.size
    assert_equal :vitoria, r.desfecho
  end

  def test_dealer_compra_ate_dezessete
    r = rodada('10', '2', '9', '3', '4', '5', 'K') # dealer 2+3 -> +4 -> +5 = 14 -> +K = estoura
    r.parar!
    assert r.dealer.estourou?
    assert_equal :vitoria, r.desfecho
  end

  def test_estourar_perde_na_hora
    r = rodada('10', '9', '6', '8', 'K')
    r.pedir!
    assert r.jogador.estourou?
    assert_equal :derrota, r.desfecho
    assert_equal 2, r.dealer.cartas.size, 'dealer nem joga'
  end

  def test_naturais
    assert_equal :blackjack, rodada('A', '9', 'K', '8').desfecho
    assert_equal :derrota, rodada('9', 'A', '8', 'K').desfecho
    assert_equal :empate, rodada('A', 'A', 'K', 'Q').desfecho
  end

  def test_empate_e_derrota
    r = rodada('10', '10', '8', '8')
    r.parar!
    assert_equal :empate, r.desfecho
    r = rodada('10', '10', '7', '9')
    r.parar!
    assert_equal :derrota, r.desfecho
  end

  def test_retornos_vem_da_economy
    eco = Arcade::Economy
    assert_equal 21, eco.vinte_e_um_retorno(:blackjack, 10)
    assert_equal 210, eco.vinte_e_um_retorno(:blackjack, 100)
    assert_equal 100, eco.vinte_e_um_retorno(:vitoria, 50)
    assert_equal 50, eco.vinte_e_um_retorno(:empate, 50)
    assert_equal 0, eco.vinte_e_um_retorno(:derrota, 50)
  end

  def test_dobro_ou_nada
    rng = Random.new(3)
    resultados = Array.new(10_000) { Arcade::Economy.dobro_ou_nada(20, rng) }
    assert(resultados.all? { |g, r| r == (g ? 40 : 0) })
    taxa = resultados.count(&:first).fdiv(resultados.size)
    assert_in_delta 0.48, taxa, 0.02
  end
end

class VinteEUmJogoTest < Minitest::Test
  include VinteEUmHelpers

  def preparar(dir, cartas)
    ctx = build_ctx(dir)
    ctx.perfil = ctx.banco.criar_perfil('Ana')
    sessao = Arcade::Core::SessaoAposta.new(ctx, V::Jogo.info)
    jogo = V::Jogo.new(ctx: ctx, sessao: sessao, rng: Random.new(1))
    V::Rodada.stub(:new, ->(aposta:, **) { rodada(*cartas, aposta: aposta) }) { jogo.update(keys(:enter)) }
    [ctx, sessao, jogo]
  end

  def gems(dir) = Arcade::Store::Banco.abrir(dir).perfil('ana').gems

  def test_aposta_e_descontada_ao_dar_as_cartas
    with_tmpdir do |dir|
      _ctx, _s, jogo = preparar(dir, %w[10 10 6 7 K])
      assert_equal :jogando, jogo.estado
      assert_equal Arcade::Economy::GEMS_INICIAIS - 10, gems(dir)
    end
  end

  def test_vitoria_oferece_dobro_e_recusar_paga_o_garantido
    with_tmpdir do |dir|
      _ctx, sessao, jogo = preparar(dir, %w[10 10 9 7 K]) # 19 x 17
      jogo.update(keys('p'))
      assert_equal :dobro, jogo.estado
      assert_equal 0, sessao.rodadas, 'ainda não liquidou'
      jogo.update(keys('n'))
      assert_equal :resultado, jogo.estado
      assert_equal 1, sessao.rodadas
      assert_equal Arcade::Economy::GEMS_INICIAIS + 10, gems(dir)
    end
  end

  def test_sair_no_meio_da_mao_perde_a_aposta_e_avisa
    with_tmpdir do |dir|
      _ctx, sessao, jogo = preparar(dir, %w[10 10 6 7 K])
      assert_includes jogo.aviso_saida, 'perde a aposta de 10'
      jogo.sair!
      assert jogo.finished?
      assert_equal 1, sessao.rodadas
      assert_equal Arcade::Economy::GEMS_INICIAIS - 10, gems(dir)
    end
  end

  def test_sair_durante_o_dobro_paga_o_garantido
    with_tmpdir do |dir|
      _ctx, _s, jogo = preparar(dir, %w[A 9 K 7]) # blackjack natural: 21 garantidos
      assert_equal :dobro, jogo.estado
      assert_includes jogo.aviso_saida, '21 gems já garantidos'
      jogo.sair!
      assert_equal Arcade::Economy::GEMS_INICIAIS - 10 + 21, gems(dir)
    end
  end

  def test_ctrl_c_durante_o_dobro_tambem_paga_o_garantido
    with_tmpdir do |dir|
      ctx = build_ctx(dir)
      ctx.perfil = ctx.banco.criar_perfil('Ana')
      app = build_app(ctx)
      partida = Arcade::UI::Screens::Partida.new(ctx, V::Jogo)
      app.manager.push(partida)
      V::Rodada.stub(:new, ->(aposta:, **) { rodada('10', '9', 'K', '8', aposta: aposta) }) do
        press(app, :enter) # dá as cartas: 20 x 17
        press(app, 'p')
      end
      assert_equal :dobro, partida.game.estado
      assert_equal :quit, press(app, :interrupt)
      assert_equal Arcade::Economy::GEMS_INICIAIS - 10 + 20, gems(dir)
    end
  end
end
