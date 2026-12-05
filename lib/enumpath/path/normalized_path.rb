# frozen_string_literal: true

module Enumpath
  class Path
    # A utility for automatically normalizing string path expressions
    class NormalizedPath < Array
      FILTER_EXPRESSION_REGEX = /[\['](\??\(.*?\))[\]']/
      INDEX_NOTATION_REGEX = /#([0-9]+)/
      QUOTES = ["'", '"'].freeze

      # @param path (see Enumpath::Path#initialize)
      # @param lenient [Boolean] whether to skip syntax validation
      def initialize(path, lenient: false)
        self.class.validate!(path, lenient: lenient)
        super(normalize(path))
      end

      # Rejects malformed string paths before normalization can reinterpret them as a shorter path.
      # Array paths are already separated into segments and are not checked here.
      #
      # @raise [Enumpath::PathError] if quotes or brackets are unbalanced, or a segment is empty
      def self.validate!(path, lenient: false)
        return if lenient || !path.is_a?(String)

        plain = path.gsub(/\\./, '')
        validate_quotes(plain, path)
        validate_brackets(plain, path)
        validate_segments(path)
      end

      def self.validate_quotes(plain, path)
        quote = nil
        plain.each_char do |char|
          if quote
            quote = nil if char == quote
          elsif QUOTES.include?(char)
            quote = char
          end
        end
        raise PathError, "malformed path #{path.inspect}: unterminated quote" unless quote.nil?
      end

      def self.validate_brackets(plain, path)
        expression = plain.gsub(/'[^']*'|"[^"]*"/, "''")
        raise PathError, "malformed path #{path.inspect}: empty bracket segment" if expression.match?(/\[\s*\]/)

        depth = 0
        expression.each_char do |char|
          depth += 1 if char == '['
          next unless char == ']'
          raise PathError, "malformed path #{path.inspect}: unmatched ']'" if depth.zero?

          depth -= 1
        end
        raise PathError, "malformed path #{path.inspect}: unmatched '['" unless depth.zero?
      end

      def self.validate_segments(path)
        return if path == '..'
        return unless path.end_with?('.') || path.include?('...')

        raise PathError, "malformed path #{path.inspect}: empty path segment"
      end

      private_class_method :validate_quotes, :validate_brackets, :validate_segments

      private

      def normalize(path)
        return path if path.is_a?(Array)

        normalized_path = path.dup
        filter_expressions = remove_filter_expressions!(normalized_path)
        replace_tokens!(normalized_path)
        restore_filter_expressions!(normalized_path, filter_expressions)
        remove_root!(normalized_path)
        normalized_path = normalized_path.split(';') # Split into segment parts
        normalized_path.reject! { |segment| segment.nil? || segment.size.zero? } # Remove blanks
        Enumpath.log('Path normalized') { { original: path, normalized: normalized_path } }
        normalized_path
      end

      # Move filter expressions (`[?(expr)]`) to the temporary array and replace with an index notation
      def remove_filter_expressions!(path)
        filter_expressions = []
        path.gsub!(FILTER_EXPRESSION_REGEX) do
          filter_expressions << Regexp.last_match(1)
          "[##{filter_expressions.size - 1}]"
        end
        filter_expressions
      end

      def replace_tokens!(path)
        path.gsub!(/'?\.'?|\['?/, ';') # Replace "'?.'?" or "['?" with ";"
        path.gsub!(/;;;|;;/, ';..;')   # Replace ";;;" or ";;" with ";..;"
        path.gsub!(/;\z|'?\]|'\z/, '') # Replace ";$" or "'?]" or "'$" with ""
      end

      # Replace index notations with their corresponding filter expressions (`?(expr)`) from the temporary array
      def restore_filter_expressions!(path, filter_expressions)
        path.gsub!(INDEX_NOTATION_REGEX) do
          filter_expressions[Regexp.last_match(1).to_i]
        end
      end

      def remove_root!(path)
        path.gsub!(/\A\$(;|\z)/, '') # Remove root operator
      end
    end
  end
end
