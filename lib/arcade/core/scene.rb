# frozen_string_literal: true

module Arcade
  module Core
    # Cena base. Subclasses implementam #update(events) e #render(canvas).
    # Uma cena só é redesenhada quando está "suja" (algo mudou).
    class Scene
      attr_accessor :manager
      attr_reader :ctx

      def initialize(ctx)
        @ctx = ctx
        @dirty = true
      end

      def update(_events) = nil
      def render(_canvas) = nil

      # Chamado quando a cena volta a ficar no topo da pilha.
      def resumed = invalidate!

      # Cenas "overlay" (diálogos) são desenhadas por cima da cena anterior.
      def overlay? = false

      def dirty? = @dirty
      def invalidate! = (@dirty = true)
      def clean! = (@dirty = false)

      def theme = ctx.theme
      def t(key, **vars) = ctx.i18n.t(key, **vars)

      def push(scene) = manager.push(scene)
      def pop = manager.pop
      def replace(scene) = manager.replace(scene)
    end
  end
end
