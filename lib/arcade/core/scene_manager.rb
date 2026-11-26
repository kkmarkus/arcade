# frozen_string_literal: true

module Arcade
  module Core
    # Pilha de cenas. Só a cena do topo recebe input e é desenhada.
    class SceneManager
      def initialize
        @stack = []
        @dirty = true
      end

      def current = @stack.last
      def empty? = @stack.empty?
      def size = @stack.size

      def push(scene)
        scene.manager = self
        @stack.push(scene)
        scene.invalidate!
        @dirty = true
        scene
      end

      def pop
        scene = @stack.pop
        current&.resumed
        @dirty = true
        scene
      end

      def replace(scene)
        @stack.pop
        push(scene)
      end

      # Esvazia a pilha até (e sem remover) a primeira cena da classe dada.
      def pop_to(klass)
        @stack.pop while @stack.size > 1 && !@stack.last.is_a?(klass)
        current&.resumed
        @dirty = true
      end

      # Avisa todas as cenas (do topo para a base) que o programa vai fechar.
      def encerrar
        @stack.reverse_each { |s| s.ao_encerrar if s.respond_to?(:ao_encerrar) }
        clear
      end

      def clear
        @stack.clear
        @dirty = true
      end

      def update(events)
        current&.update(events)
      end

      def dirty? = @dirty || current&.dirty?
      def invalidate! = (@dirty = true)

      def render(canvas)
        below = @stack[-2]
        below.render(canvas) if current&.overlay? && below
        current&.render(canvas)
        current&.clean!
        @dirty = false
      end
    end
  end
end
