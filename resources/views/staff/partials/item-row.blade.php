<div @class(['line','slim' => $mode === 'sale']) data-line>
    @if($mode === 'return')
        <label class="field">
            <span>Barang dari penerimaan</span>
            <select name="items[{{ $index }}][iddetail_penerimaan]" data-detail-select data-item-field="iddetail_penerimaan" required>
                <option value="">Pilih barang</option>
                @foreach($eligible as $detail)
                    <option value="{{ $detail->iddetail_penerimaan }}" data-receipt="{{ $detail->idpenerimaan }}" @selected((string) ($item['iddetail_penerimaan'] ?? '') === (string) $detail->iddetail_penerimaan)>
                        {{ $detail->nama }} (bisa retur {{ $detail->sisa }})
                    </option>
                @endforeach
            </select>
        </label>
    @else
        <label class="field">
            <span>Barang</span>
            <select name="items[{{ $index }}][idbarang]" data-item-field="idbarang" required>
                <option value="">Pilih barang</option>
                @foreach($products as $product)
                    @php($unitPrice = $mode === 'sale' ? (($cashier ?? false) ? $product->harga_jual : $product->harga_dasar) : null)
                    <option value="{{ $product->idbarang }}" @if($mode === 'sale') data-price="{{ $unitPrice }}" @endif @selected((string) ($item['idbarang'] ?? '') === (string) $product->idbarang)>
                        {{ $product->nama }}@if($mode === 'sale'){{ ($cashier ?? false) ? ' · Rp' : ' · dasar Rp' }}{{ number_format($unitPrice, 0, ',', '.') }} · stok {{ $product->stok }}@endif
                    </option>
                @endforeach
            </select>
        </label>
    @endif
    <label class="field"><span>Jumlah</span><input name="items[{{ $index }}][jumlah]" data-item-field="jumlah" type="number" min="1" max="2147483647" step="1" value="{{ $item['jumlah'] ?? 1 }}" required></label>
    @if($mode === 'order')
        <label class="field"><span>Harga beli (Rp)</span><input name="items[{{ $index }}][harga_satuan]" data-item-field="harga_satuan" type="number" min="0" max="2147483647" step="1" value="{{ $item['harga_satuan'] ?? '' }}" required></label>
    @elseif($mode === 'return')
        <label class="field"><span>Alasan</span><input name="items[{{ $index }}][alasan]" data-item-field="alasan" maxlength="200" value="{{ $item['alasan'] ?? '' }}" required></label>
    @endif
    <button class="button danger tiny remove-line" type="button" data-remove-line aria-label="Hapus baris" hidden>Hapus</button>
</div>
