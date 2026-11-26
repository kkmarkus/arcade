# frozen_string_literal: true

module Arcade
  module Games
    module Bum
      # Lógica pura do Bum!: grade de minas escondidas.
      # As minas só são sorteadas na primeira jogada, longe da casa escolhida,
      # então a primeira jogada é sempre segura (e sempre abre uma área).
      class Regras
        TAMANHOS = {
          pequeno: { largura: 9, altura: 9, minas: 10 },
          medio: { largura: 16, altura: 16, minas: 40 },
          grande: { largura: 30, altura: 16, minas: 99 }
        }.freeze

        attr_reader :largura, :altura, :total_minas, :estado, :explodiu

        def initialize(tamanho: :pequeno, rng: Random.new, largura: nil, altura: nil, minas: nil)
          cfg = TAMANHOS.fetch(tamanho)
          @largura = largura || cfg[:largura]
          @altura = altura || cfg[:altura]
          @total_minas = minas || cfg[:minas]
          @rng = rng
          @minas = nil
          @abertas = Array.new(@altura) { Array.new(@largura, false) }
          @bandeiras = Array.new(@altura) { Array.new(@largura, false) }
          @estado = :jogando
          @explodiu = nil
        end

        def iniciado? = !@minas.nil?
        def venceu? = @estado == :venceu
        def perdeu? = @estado == :perdeu
        def encerrado? = @estado != :jogando

        def mina?(x, y) = iniciado? && @minas[y][x]
        def aberta?(x, y) = @abertas[y][x]
        def bandeira?(x, y) = @bandeiras[y][x]
        def bandeiras = @bandeiras.sum { |linha| linha.count(true) }
        def minas_restantes = @total_minas - bandeiras

        def vizinhas(x, y)
          [-1, 0, 1].product([-1, 0, 1]).filter_map do |dx, dy|
            nx = x + dx
            ny = y + dy
            [nx, ny] if !(dx.zero? && dy.zero?) && dentro?(nx, ny)
          end
        end

        def numero(x, y) = vizinhas(x, y).count { |vx, vy| mina?(vx, vy) }

        # Abre uma casa. Retorna :aberta, :explodiu, :venceu ou :ignorada.
        def abrir(x, y)
          return :ignorada if encerrado? || !dentro?(x, y) || bandeira?(x, y)
          return abrir_vizinhas(x, y) if aberta?(x, y)

          sortear_minas(x, y) unless iniciado?
          if mina?(x, y)
            @explodiu = [x, y]
            @estado = :perdeu
            return :explodiu
          end

          inundar(x, y)
          verificar_vitoria
        end

        def alternar_bandeira(x, y)
          return false if encerrado? || aberta?(x, y)

          @bandeiras[y][x] = !@bandeiras[y][x]
          true
        end

        # Para testes: posiciona as minas manualmente.
        def plantar!(posicoes)
          @minas = Array.new(@altura) { Array.new(@largura, false) }
          posicoes.each { |x, y| @minas[y][x] = true }
          @total_minas = posicoes.size
          self
        end

        private

        def dentro?(x, y) = x.between?(0, @largura - 1) && y.between?(0, @altura - 1)

        def sortear_minas(x, y)
          protegidas = [[x, y], *vizinhas(x, y)]
          candidatas = (0...@altura).flat_map { |cy| (0...@largura).map { |cx| [cx, cy] } } - protegidas
          # Em grades minúsculas, protege só a casa clicada.
          candidatas = (0...@altura).flat_map { |cy| (0...@largura).map { |cx| [cx, cy] } } - [[x, y]] if
            candidatas.size < @total_minas
          plantar!(candidatas.sample(@total_minas, random: @rng))
        end

        # Abre a casa e, se for zero, espalha para as vizinhas (sem recursão).
        def inundar(x, y)
          pilha = [[x, y]]
          until pilha.empty?
            cx, cy = pilha.pop
            next if aberta?(cx, cy) || bandeira?(cx, cy)

            @abertas[cy][cx] = true
            next unless numero(cx, cy).zero?

            vizinhas(cx, cy).each { |v| pilha << v unless aberta?(*v) }
          end
        end

        # Clicar num número com a quantidade certa de bandeiras abre as vizinhas restantes.
        def abrir_vizinhas(x, y)
          viz = vizinhas(x, y)
          return :ignorada unless viz.count { |v| bandeira?(*v) } == numero(x, y)

          viz.each do |vx, vy|
            next if aberta?(vx, vy) || bandeira?(vx, vy)

            if mina?(vx, vy)
              @explodiu = [vx, vy]
              @estado = :perdeu
              return :explodiu
            end
            inundar(vx, vy)
          end
          verificar_vitoria
        end

        def verificar_vitoria
          fechadas = @abertas.sum { |linha| linha.count(false) }
          return :aberta unless fechadas == @total_minas

          @estado = :venceu
          :venceu
        end
      end
    end
  end
end
