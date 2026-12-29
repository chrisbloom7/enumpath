# frozen_string_literal: true

module Enumpath
  class Path
    # A utility for automatically normalizing string path expressions
    class NormalizedPath < Array
      FILTER_EXPRESSION_REGEX = /[\['](\??\(.*?\))[\]']/
      INDEX_NOTATION_REGEX = /#([0-9]+)/
      # One quoted child (`['key']`) or a quoted union (`['a','b']`). A key may contain `]`, so only the
      # closing quote ends it.
      QUOTED_CHILD_REGEX = /\[(?:'[^']*'|"[^"]*")(?:\s*,\s*(?:'[^']*'|"[^"]*"))*\]/
      QUOTED_KEY_REGEX = /'([^']*)'|"([^"]*)"/

      # @param path (see Enumpath::Path#initialize)
      def initialize(path)
        super(normalize(path))
      end

      private

      def normalize(path)
        return path if path.is_a?(Array)

        normalized_path = path.dup
        marker = placeholder_marker(normalized_path)
        quoted_children = tokenize!(normalized_path, marker)
        normalized_path = split_segments(normalized_path, quoted_children, marker)
        normalized_path.reject! { |segment| segment.nil? || segment.size.zero? } # Remove blanks
        Enumpath.log('Path normalized') { { original: path, normalized: normalized_path } }
        normalized_path
      end

      # Rewrite the path string in place into `;`-separated segments. Returns the quoted children removed from it.
      def tokenize!(path, marker)
        filter_expressions = remove_filter_expressions!(path)
        quoted_children = remove_quoted_children!(path, marker)
        replace_tokens!(path)
        restore_filter_expressions!(path, filter_expressions)
        remove_root!(path)
        quoted_children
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

      # A placeholder prefix that does not occur anywhere in the original path, so a literal key can never be
      # mistaken for a placeholder
      def placeholder_marker(path)
        marker = '#q'
        marker += 'q' while path.include?(marker)
        marker
      end

      # Move quoted bracket children (`['key']` and `["key"]`) to the temporary array so that any `.`, `;` or
      # `[` inside the key is taken literally. RFC 9535 allows both quote styles. A quoted union
      # (`['a.b','c']`) is stored as an array of its member keys, so a member that contains a comma or a dot
      # is still one member; the Union operator applies an array segment member by member.
      def remove_quoted_children!(path, marker)
        quoted_children = []
        path.gsub!(QUOTED_CHILD_REGEX) do |match|
          members = match.scan(QUOTED_KEY_REGEX).map { |single, double| single || double }
          quoted_children << (members.size == 1 ? members.first : members)
          "[#{marker}#{quoted_children.size - 1}]"
        end
        quoted_children
      end

      # Split into segment parts, then put the quoted children back as whole segments
      def split_segments(path, quoted_children, marker)
        placeholder = /\A#{Regexp.escape(marker)}([0-9]+)\z/
        path.split(';').map! do |segment|
          match = placeholder.match(segment)
          match ? quoted_children[match[1].to_i] : segment
        end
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
