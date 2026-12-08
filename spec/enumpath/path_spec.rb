# frozen_string_literal: true

RSpec.describe Enumpath::Path do
  let(:path) { '$.workers' }
  let(:subject) { described_class.new(path) }
  let(:normalized_path) { Enumpath::Path::NormalizedPath.new(path) }

  describe '.new' do
    it 'automatically normalizes string paths' do
      expect(subject.path).to eq(normalized_path)
    end

    context 'with an array of path segments' do
      let(:path) { ['workers', '..', 'name'] }
      let(:enum) { { workers: [{ name: 'Barry' }, { name: 'Kari', helpers: [{ name: 'Larry' }] }] } }

      after { Enumpath.path_cache.reset }

      it 'uses the segments as they are, without normalizing' do
        expect(subject.path).to eq(path)
      end

      it 'applies the segments to the enumerable' do
        expect(subject.apply(enum)).to eq(%w[Barry Kari Larry])
      end

      it 'converts non-string segments to strings' do
        expect(described_class.new(['workers', 1, 'name']).apply(enum)).to eq(['Kari'])
      end

      it 'does not use the path cache' do
        expect(Enumpath.path_cache).not_to receive(:get_or_set)
        subject
      end

      it 'does not change the caller array' do
        expect { subject.apply(enum) }.not_to(change { path.dup })
      end
    end

    context 'with a path that is neither a string nor an array' do
      [nil, :workers, 1].each do |invalid_path|
        it "raises an ArgumentError for #{invalid_path.inspect}" do
          expect { described_class.new(invalid_path) }
            .to raise_error(ArgumentError, 'path must be a String or an Array of path segments')
        end
      end
    end

    context 'path cache' do
      let(:uncached_path) { double('UncachedPath') }

      after { Enumpath.path_cache.reset }

      it 'fetchs normalized paths from the path cache if they exist' do
        Enumpath.path_cache.set(path, uncached_path)
        expect { subject.path }.not_to change { Enumpath.path_cache.get(path) }.from(uncached_path)
        expect(subject.path).to eq(uncached_path)
      end

      it 'adds normalized paths to the cache if they do not exist yet' do
        expect { subject.path }.to change { Enumpath.path_cache.get(path) }.from(nil).to(normalized_path)
      end
    end
  end

  describe '#apply' do
    let(:enum) { { workers: workers } }
    let(:workers) { %w[Barry Kari Larry Laurie] }

    it 'calls #trace with the normalized path and the enumerable' do
      expect(subject).to receive(:trace).with(normalized_path, enum, [], 0, {})
      subject.apply(enum)
    end

    it 'returns a Enumpath::Results array' do
      expect(subject.apply(enum)).to be_a(Enumpath::Results)
    end

    it 'clears the results between calls' do
      subject.apply(enum)
      expect { subject.apply({}) }.to change { subject.results.empty? }.from(false).to(true)
    end

    context 'with deeply nested data' do
      let(:depth) { 5_000 }
      let(:enum) do
        root = {}
        depth.times.reduce(root) { |hash, _| hash['a'] = {} }['x'] = 1
        root
      end

      it 'applies recursive descent without overflowing the stack' do
        expect(described_class.new('..x').apply(enum)).to eq([1])
      end

      it 'applies a long chain of child segments without overflowing the stack' do
        expect(described_class.new(['a'] * depth + ['x']).apply(enum)).to eq([1])
      end

      it 'resolves the full path' do
        path = described_class.new('..x', result_type: :path).apply(enum).first
        expect(path).to eq("$#{"['a']" * depth}['x']")
      end
    end

    context 'when the data is traced with a stack instead of recursion' do
      let(:enum) do
        { store: { book: [{ title: 'A', price: 8, tags: %w[x y] }, { title: 'B', price: 12, tags: [] }],
                   bicycle: { color: 'red', price: 19.95 } } }
      end
      let(:paths) do
        ['$..price', '$..*', '$.store..tags[*]', '$..book[?(@.price > 10)].title', '$..[0,1]', '$.store.*..price']
      end

      it 'returns the same results in the same order' do
        expected = paths.map { |path| described_class.new(path, result_type: :path).apply(enum).to_a }
        stub_const('Enumpath::Path::MAX_RECURSION_DEPTH', 0)
        expect(paths.map { |path| described_class.new(path, result_type: :path).apply(enum).to_a }).to eq(expected)
      end
    end

    [200, 0].each do |max_depth|
      context "with cyclic data (MAX_RECURSION_DEPTH #{max_depth})" do
        before { stub_const('Enumpath::Path::MAX_RECURSION_DEPTH', max_depth) }

        it 'does not descend into a hash that recursive descent is already inside of' do
          hash = { x: 1 }
          hash[:self] = hash
          expect(described_class.new('..x', result_type: :path).apply(hash)).to eq(["$['x']"])
          expect(described_class.new('..*', result_type: :path).apply(hash)).to eq(["$['x']", "$['self']"])
        end

        it 'does not descend into an array that recursive descent is already inside of' do
          outer = [1]
          inner = [2, outer]
          outer << inner
          expect(described_class.new('..*', result_type: :path).apply(outer))
            .to eq(['$[0]', '$[1]', '$[1][0]', '$[1][1]'])
        end

        it 'still visits data that is referenced twice without a cycle' do
          shared = { k: 1 }
          expect(described_class.new('..k', result_type: :path).apply({ l: shared, r: shared }))
            .to eq(["$['l']['k']", "$['r']['k']"])
        end

        it 'follows an explicit path around a cycle' do
          hash = { x: 1 }
          hash[:self] = hash
          expect(described_class.new('$.self.self.x').apply(hash)).to eq([1])
        end
      end
    end
  end
end
