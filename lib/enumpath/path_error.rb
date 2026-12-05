# frozen_string_literal: true

module Enumpath
  # Raised when a string path has unbalanced quotes or brackets, or an empty segment.
  class PathError < ArgumentError
  end
end
