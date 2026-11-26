# frozen_string_literal: true

require 'test_helper'

class PersistenciaTest < Minitest::Test
  Persistencia = Arcade::Store::Persistencia
  Migracoes = Arcade::Store::Migracoes

  def dados_com(nome)
    d = Migracoes.novo
    d['perfis'][nome.downcase] = Migracoes.perfil_base(nome, gems: 123)
    d
  end

  def test_primeira_execucao_sem_arquivo
    with_tmpdir do |dir|
      carga = Persistencia.new(dir).carregar
      assert_equal Migracoes::VERSAO_ATUAL, carga.dados['version']
      assert_empty carga.dados['perfis']
      assert_empty carga.avisos
    end
  end

  def test_grava_e_le_de_volta_com_bak
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      p.gravar(dados_com('Ana'))
      refute File.exist?(p.bak_path), 'primeira gravação não tem o que copiar para .bak'
      p.gravar(dados_com('Bia'))
      assert_equal %w[bia], Persistencia.new(dir).carregar.dados['perfis'].keys
      assert_equal %w[ana], JSON.parse(File.read(p.bak_path))['perfis'].keys
      refute File.exist?(p.tmp_path)
    end
  end

  def test_gravacao_interrompida_antes_do_rename_preserva_arquivo
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      p.gravar(dados_com('Ana'))
      File.stub(:rename, ->(*) { raise Errno::EIO, 'disco sumiu' }) do
        assert_raises(Errno::EIO) { p.gravar(dados_com('Bia')) }
      end
      refute File.exist?(p.tmp_path), 'tmp deve ser limpo após falha'
      assert_equal %w[ana], Persistencia.new(dir).carregar.dados['perfis'].keys
    end
  end

  def test_tmp_orfao_de_queda_e_ignorado
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      p.gravar(dados_com('Ana'))
      File.write(p.tmp_path, '{"version": 2, "perfis": {"meio-escri') # processo morreu escrevendo
      carga = Persistencia.new(dir).carregar
      assert_equal %w[ana], carga.dados['perfis'].keys
      assert_empty carga.avisos
      refute File.exist?(p.tmp_path)
    end
  end

  def test_json_corrompido_restaura_bak_e_guarda_copia
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      p.gravar(dados_com('Ana'))
      p.gravar(dados_com('Bia')) # agora .bak = Ana
      File.write(p.path, '{ isso não é json')
      carga = Persistencia.new(dir).carregar
      assert_equal %w[ana], carga.dados['perfis'].keys
      assert_includes carga.avisos, :arquivo_corrompido
      assert_includes carga.avisos, :backup_restaurado
      assert_equal 1, Dir[File.join(dir, 'arcade.json.corrompido-*')].size
      assert_equal %w[ana], JSON.parse(File.read(p.path))['perfis'].keys, 'principal restaurado do .bak'
    end
  end

  def test_json_corrompido_sem_backup_comeca_do_zero_sem_apagar_o_ruim
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      File.write(p.path, 'lixo')
      carga = p.carregar
      assert_empty carga.dados['perfis']
      assert_includes carga.avisos, :sem_backup
      assert_equal(['lixo'], Dir[File.join(dir, 'arcade.json.corrompido-*')].map { |f| File.read(f) })
    end
  end

  def test_nunca_sobrescreve_perfis_com_dados_vazios
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      p.gravar(dados_com('Ana'))
      assert_raises(Persistencia::DadosVaziosError) { p.gravar(Migracoes.novo) }
      assert_raises(Persistencia::DadosVaziosError) { p.gravar({}) }
      assert_raises(Persistencia::DadosVaziosError) { p.gravar(nil) }
      assert_equal %w[ana], p.carregar.dados['perfis'].keys
    end
  end

  def test_migracao_v1_para_v2
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      v1 = { 'version' => 1, 'jogadores' => [
        { 'nome' => 'José', 'gems' => 300, 'recordes' => { 'snake' => 40 } },
        { 'nome' => 'Lia', 'gems' => 50 }
      ] }
      File.write(p.path, JSON.generate(v1))
      carga = p.carregar
      d = carga.dados
      assert_includes carga.avisos, :dados_migrados
      assert_equal 2, d['version']
      assert_equal %w[jose lia], d['perfis'].keys.sort
      assert_equal 300, d['perfis']['jose']['gems']
      assert_equal 40, d['perfis']['jose']['stats']['snake']['melhor']
      assert_equal 'jose', d['ranking']['snake'].first['perfil']
      assert_equal 'pt-BR', d['config']['idioma']
      # Gravou no formato novo e guardou o v1 no .bak.
      assert_equal 2, JSON.parse(File.read(p.path))['version']
      assert_equal 1, JSON.parse(File.read(p.bak_path))['version']
    end
  end

  def test_arquivo_sem_version_e_tratado_como_v1
    dados, migrou = Migracoes.migrar({ 'jogadores' => [{ 'nome' => 'Ana', 'gems' => 1 }] })
    assert migrou
    assert_equal 2, dados['version']
  end

  def test_versao_futura_nao_e_tocada
    with_tmpdir do |dir|
      p = Persistencia.new(dir)
      File.write(p.path, JSON.generate({ 'version' => 99, 'perfis' => {} }))
      assert_raises(Migracoes::VersaoFuturaError) { p.carregar }
      assert_equal 99, JSON.parse(File.read(p.path))['version']
    end
  end

  def test_paths_por_plataforma
    paths = Arcade::Store::Paths
    assert_equal '/x/arcade', paths.data_dir(env: { 'XDG_DATA_HOME' => '/x' }, windows: false)
    assert_equal '/h/.local/share/arcade', paths.data_dir(env: {}, windows: false, home: '/h')
    assert_equal File.join('C:/Users/a/AppData/Roaming', 'arcade'),
                 paths.data_dir(env: { 'APPDATA' => 'C:/Users/a/AppData/Roaming' }, windows: true)
    assert_equal '/t', paths.data_dir(env: { 'ARCADE_DATA_DIR' => '/t' })
  end
end
