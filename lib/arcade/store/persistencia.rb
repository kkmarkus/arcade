# frozen_string_literal: true

require 'json'
require 'fileutils'
require_relative 'migracoes'

module Arcade
  module Store
    # Leitura e gravação atômica do arquivo de dados.
    #
    # Gravação: escreve em arcade.json.tmp, faz fsync, copia o arquivo atual para
    # arcade.json.bak e então File.rename(tmp, arquivo). Se o processo morrer no meio,
    # o arquivo principal continua íntegro (ou o .bak está lá).
    #
    # Leitura: se o JSON estiver corrompido, guarda uma cópia do arquivo ruim,
    # restaura o .bak e avisa. Nunca sobrescreve dados existentes com dados vazios.
    class Persistencia
      ARQUIVO = 'arcade.json'

      class DadosVaziosError < StandardError; end

      Carga = Data.define(:dados, :avisos)

      attr_reader :dir

      def initialize(dir)
        @dir = dir
      end

      def path = File.join(@dir, ARQUIVO)
      def bak_path = "#{path}.bak"
      def tmp_path = "#{path}.tmp"

      def carregar
        avisos = []
        FileUtils.rm_f(tmp_path) # sobra de uma gravação interrompida: o principal está íntegro

        dados = if File.exist?(path)
                  ler_principal(avisos)
                elsif File.exist?(bak_path)
                  avisos << :arquivo_sumiu_bak_restaurado
                  restaurar_bak(avisos)
                end
        dados ||= Migracoes.novo

        dados, migrou = Migracoes.migrar(dados)
        if migrou
          avisos << :dados_migrados
          gravar(dados)
        end
        Carga.new(dados: dados, avisos: avisos)
      end

      def gravar(dados)
        validar!(dados)
        FileUtils.mkdir_p(@dir)
        json = JSON.pretty_generate(dados)
        File.open(tmp_path, 'wb') do |f|
          f.write(json)
          f.flush
          f.fsync
        end
        FileUtils.cp(path, bak_path) if File.exist?(path) && json_valido?(path)
        File.rename(tmp_path, path)
        true
      rescue SystemCallError, IOError
        FileUtils.rm_f(tmp_path)
        raise
      end

      private

      def ler_principal(avisos)
        JSON.parse(File.read(path, mode: 'rb', encoding: 'UTF-8'))
      rescue JSON::ParserError, EncodingError
        guardar_corrompido
        avisos << :arquivo_corrompido
        restaurar_bak(avisos)
      end

      def restaurar_bak(avisos)
        unless File.exist?(bak_path)
          avisos << :sem_backup
          return nil
        end

        dados = JSON.parse(File.read(bak_path, mode: 'rb', encoding: 'UTF-8'))
        FileUtils.cp(bak_path, path)
        avisos << :backup_restaurado
        dados
      rescue JSON::ParserError, EncodingError
        avisos << :backup_corrompido
        nil
      end

      # Mantém o arquivo ruim para inspeção em vez de apagá-lo.
      def guardar_corrompido
        destino = "#{path}.corrompido-#{Time.now.strftime('%Y%m%d%H%M%S')}"
        FileUtils.mv(path, destino)
      end

      def json_valido?(file)
        JSON.parse(File.read(file, mode: 'rb', encoding: 'UTF-8'))
        true
      rescue JSON::ParserError, EncodingError
        false
      end

      def validar!(dados)
        unless dados.is_a?(Hash) && dados['perfis'].is_a?(Hash) && dados['version']
          raise DadosVaziosError, 'estrutura de dados inválida; gravação recusada'
        end
        return unless dados['perfis'].empty? && perfis_no_disco.positive?

        raise DadosVaziosError, 'recusando sobrescrever perfis existentes com dados vazios'
      end

      def perfis_no_disco
        return 0 unless File.exist?(path)

        (JSON.parse(File.read(path, mode: 'rb', encoding: 'UTF-8'))['perfis'] || {}).size
      rescue JSON::ParserError, EncodingError
        0
      end
    end
  end
end
