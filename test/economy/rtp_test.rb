# frozen_string_literal: true

require 'test_helper'

# Prova por simulação que os jogos de aposta devolvem, em média, entre 90% e 97%
# do que foi apostado. Seed fixa: o resultado é sempre o mesmo.
class RtpTest < Minitest::Test
  RODADAS = 1_000_000
  FAIXA = (0.90..0.97)
  V = Arcade::Games::VinteEUm
  E = Arcade::Economy

  def assert_rtp(rtp, nome)
    assert_includes FAIXA, rtp, "#{nome}: RTP #{(rtp * 100).round(3)}% fora de 90%..97%"
  end

  def test_caca_niquel_um_milhao_de_giros
    rng = Random.new(20_261_126)
    aposta = 10
    retorno = 0
    RODADAS.times { retorno += E.caca_niquel_retorno(E.caca_niquel_sortear(rng), aposta) }
    rtp = retorno.fdiv(RODADAS * aposta)
    assert_rtp(rtp, 'Caça-Níquel')
    assert_in_delta E.caca_niquel_rtp_exato.to_f, rtp, 0.01, 'simulação deve bater com o cálculo exato'
  end

  # Estratégia básica = o melhor que o jogador consegue com pedir/parar.
  def test_vinte_e_um_um_milhao_de_maos_com_estrategia_basica
    assert_rtp(simular_vinte_e_um(RODADAS, :basica), 'Vinte e Um (estratégia básica)')
  end

  def test_vinte_e_um_sempre_arriscando_o_dobro_ou_nada
    assert_rtp(simular_vinte_e_um(200_000, :basica, dobro: true), 'Vinte e Um (sempre Double or Nothing)')
  end

  def test_vinte_e_um_jogador_que_imita_o_dealer
    assert_rtp(simular_vinte_e_um(200_000, :imitar_dealer), 'Vinte e Um (imitando o dealer)')
  end

  private

  def simular_vinte_e_um(rodadas, estrategia, dobro: false)
    rng = Random.new(20_261_126)
    aposta = 10
    retorno = 0
    rodadas.times do
      r = V::Rodada.new(aposta: aposta, rng: rng)
      until r.encerrada?
        V::Estrategia.public_send(estrategia, r.jogador, r.dealer.cartas.first) == :pedir ? r.pedir! : r.parar!
      end
      valor = r.retorno
      valor = E.dobro_ou_nada(valor, rng).last if dobro && valor > aposta
      retorno += valor
    end
    retorno.fdiv(rodadas * aposta)
  end
end
