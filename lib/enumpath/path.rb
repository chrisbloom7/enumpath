# frozen_string_literal: true

require 'enumpath/path/normalized_path'

module Enumpath
  # A mechanism for applying path expressions to enumerables and tracking results
  class Path
    # Paths are traced by recursion up to this nesting level, and with an explicit stack below it, so deeply nested
    # data cannot overflow the Ruby stack
    MAX_RECURSION_DEPTH = 200

    # @return [Enumpath::Path::NormalizedPath] the normalized path
    attr_reader :path

    # @return [Enumpath::Results] the current results array
    attr_reader :results

    # @param path [String, Array<String>] the path expression to apply to the enumerable, or an array of path segments
    # @raise [ArgumentError] if the path is neither a String nor an Array
    # @param result_type (see Enumpath::Results#initialize)
    def initialize(path, result_type: nil)
      @path = path
      normalize!
      @results = Enumpath::Results.new(result_type: result_type)
    end

    # Apply the path expression against an enumerable
    #
    # @note Calling this method resets the previous results array
    #
    # @param enum [Enumerable] the enumerable to apply the path to
    # @return [Enumpath::Results] an array of resolved values or paths
    def apply(enum)
      results.clear
      trace(@path.dup, enum, [], 0, {}.compare_by_identity)
      results
    end

    private

    # Applies the next normalized path segment to enumerable and keeps track of resolved path segments. This method
    # recursively yields to itself via each Operator subclass's {#apply} method, down to {MAX_RECURSION_DEPTH}, where
    # {#trace_with_stack} takes over. If there are no remaining path segments then it stores a new result in the
    # results array effectively ending processing on that branch of the original enumerator.
    #
    # @param path_segments [Array] an array containing the normalized path segments to be resolved
    # @param enum [Enumerable] the object to apply the next normalized path segment to
    # @param resolved_path [Array] an array containing the static path segments that have been resolved so far
    # @param nesting_level [Integer] used to set the indentation level for {Enumpath::Logger}
    # @param descending [Hash] each enumerable that recursive descent is inside of, compared by identity
    # @return [void]
    def trace(path_segments, enum, resolved_path, nesting_level, descending)
      return trace_with_stack(path_segments, enum, resolved_path, nesting_level, descending) if
        nesting_level >= MAX_RECURSION_DEPTH

      entered = apply_segments(path_segments, enum, resolved_path, nesting_level, descending) do |s, e, c|
        trace(s, e, c, nesting_level + 1, descending)
      end
      descending.delete(enum) if entered
      Enumpath.logger.level = nesting_level if Enumpath.verbose
    end

    # Does what {#trace} does, in the same order, without recursion: the next steps are kept on a stack. A `nil` step
    # marks where a recursive descent into an enumerable ends.
    def trace_with_stack(path_segments, enum, resolved_path, nesting_level, descending)
      stack = [[path_segments, enum, resolved_path, nesting_level]]
      while (current = stack.pop)
        segments, value, path, level = current
        next descending.delete(value) if segments.nil?

        next_steps = []
        entered = apply_segments(segments, value, path, level, descending) { |*next_step| next_steps << next_step }
        stack << [nil, value] if entered
        stack.concat(next_steps.reverse_each.map { |s, e, c| [s, e, c, level + 1] })
      end
    end

    # Stores a result, or applies the next path segment and yields each next step. Returns true when this step entered
    # a recursive descent into enum: the caller removes enum from `descending` once everything below it is traced.
    def apply_segments(path_segments, enum, resolved_path, nesting_level, descending, &block)
      Enumpath.logger.level = nesting_level if Enumpath.verbose
      return store(resolved_path, enum) if path_segments.empty?

      Enumpath.log('Applying') { { operator: path_segments, to: enum } }
      operator = Enumpath::Operator.detect(path_segments.first, enum)
      if operator.is_a?(Enumpath::Operator::RecursiveDescent)
        descend(operator, path_segments[1..], enum, resolved_path, descending, &block)
      else
        operator&.apply(path_segments[1..], enum, resolved_path, &block)
        false
      end
    end

    def store(resolved_path, enum)
      Enumpath.log('Storing') { { resolved_path: resolved_path, enum: enum } }
      results.store(resolved_path, enum)
      false
    end

    # Recursive descent yields enum itself first, then each of its enumerable members. A member that recursive descent
    # is already inside of (cyclic data) is not descended into again.
    def descend(operator, remaining_path, enum, resolved_path, descending)
      entered = !descending.key?(enum)
      descending[enum] = true
      itself = true
      operator.apply(remaining_path, enum, resolved_path) do |s, e, c|
        yield(s, e, c) if itself || !descending.key?(e)
        itself = false
      end
      entered
    end

    # String paths are normalized once and cached. An array is already a list of path segments, so it only has its
    # segments converted to strings and never touches the cache.
    def normalize!
      @path = case @path
              when String then Enumpath.path_cache.get_or_set(@path) { Enumpath::Path::NormalizedPath.new(@path) }
              when Array then Enumpath::Path::NormalizedPath.new(@path.map(&:to_s))
              else raise ArgumentError, 'path must be a String or an Array of path segments'
              end
    end
  end
end
