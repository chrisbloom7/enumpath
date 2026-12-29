# frozen_string_literal: true

RSpec.describe 'Quoted bracket children' do
  describe 'Enumpath::Path::NormalizedPath' do
    it 'takes a double-quoted bracket child literally, even when it contains a dot' do
      expect(Enumpath::Path::NormalizedPath.new('$["a.b"]')).to eq(['a.b'])
      expect(Enumpath::Path::NormalizedPath.new('$.x["a.b"].y')).to eq(%w[x a.b y])
      expect(Enumpath::Path::NormalizedPath.new('$["a.b"]["c.d"]')).to eq(%w[a.b c.d])
      expect(Enumpath::Path::NormalizedPath.new('$[\'a.b\']["c.d"]')).to eq(%w[a.b c.d])
    end

    it 'does not split a double-quoted child on an operator character' do
      expect(Enumpath::Path::NormalizedPath.new('$["a,b"]')).to eq(['a,b'])
      expect(Enumpath::Path::NormalizedPath.new('$["a;b"]')).to eq(['a;b'])
      expect(Enumpath::Path::NormalizedPath.new('$["a*"]')).to eq(['a*'])
    end
  end

  describe 'Enumpath.apply' do
    it 'resolves a double-quoted key that contains a dot' do
      expect(Enumpath.apply('$["a.b"]', { 'a.b' => 1 })).to eq([1])
    end

    it 'strips the quotes instead of keeping them in the key' do
      expect(Enumpath.apply('$["a.b"]', { '"a.b"' => 2 })).to eq([])
      expect(Enumpath.apply('$["c"]', { 'c' => 3 })).to eq([3])
    end

    it 'treats single-quoted and double-quoted children the same way' do
      data = { 'a.b' => 1, 'c' => 2 }
      expect(Enumpath.apply("$['a.b']", data)).to eq(Enumpath.apply('$["a.b"]', data))
    end

    it 'resolves a quoted key that contains a closing bracket' do
      expect(Enumpath.apply("$['a]b']", { 'a]b' => 1 })).to eq([1])
      expect(Enumpath.apply('$["a]b"]', { 'a]b' => 1 })).to eq([1])
      expect(Enumpath::Path::NormalizedPath.new("$['a]b'].c")).to eq(['a]b', 'c'])
    end

    it 'resolves every member of a quoted union, including a dotted key' do
      data = { 'a.b' => 1, 'c' => 2 }
      expect(Enumpath.apply("$['a.b','c']", data)).to eq([1, 2])
      expect(Enumpath.apply('$["a.b", "c"]', data)).to eq([1, 2])
      expect(Enumpath.apply("$['a.b','c'].d", { 'a.b' => { 'd' => 1 }, 'c' => { 'd' => 2 } })).to eq([1, 2])
    end

    it 'keeps a quoted union member that contains a comma or a bracket as one member' do
      data = { 'a,b' => 1, 'c]d' => 2, 'e' => 3 }
      expect(Enumpath.apply("$['a,b','c]d','e']", data)).to eq([1, 2, 3])
    end
  end
end
