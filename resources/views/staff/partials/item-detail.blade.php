@if(count($items))
    <div class="table-scroll"><table class="data-table">
        <thead><tr><th scope="col">Barang</th><th scope="col" class="num">Jumlah</th><th scope="col" class="num">Harga satuan</th><th scope="col" class="num">Subtotal</th></tr></thead>
        <tbody>
        @foreach($items as $item)
            <tr>
                <td class="wrap-cell">{{ $item->nama }}@isset($item->nama_toko)<br><small class="muted">{{ $item->nama_toko }}</small>@endisset</td><td class="num">{{ $item->jumlah }}</td>
                <td class="num">Rp{{ number_format($item->harga_satuan, 0, ',', '.') }}</td>
                <td class="num">Rp{{ number_format($item->subtotal, 0, ',', '.') }}</td>
            </tr>
        @endforeach
        </tbody>
    </table></div>
@else
    <p class="empty-state">Belum ada barang dalam dokumen ini.</p>
@endif
