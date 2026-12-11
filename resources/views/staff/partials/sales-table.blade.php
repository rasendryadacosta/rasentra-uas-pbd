@if(count($sales))
    <div class="table-scroll">
        <table class="data-table">
            <thead><tr>
                <th scope="col">Nota</th><th scope="col">Waktu</th>
                @if(session('staff.idrole') !== 4)
                    <th scope="col">Dicatat oleh</th><th scope="col">Margin</th><th scope="col" class="num">Nilai margin</th>
                @endif
                <th scope="col" class="num">Total</th>
            </tr></thead>
            <tbody>
                @foreach($sales as $entry)
                    <tr>
                        <td><a href="{{ route('staff.sales.show', $entry->idpenjualan) }}">#{{ $entry->idpenjualan }}</a></td>
                        <td>{{ $entry->waktu }}</td>
                        @if(session('staff.idrole') !== 4)
                            <td>{{ $entry->username }}</td>
                            <td><span @class(['status', 'good' => $entry->margin_aktif])>{{ $entry->margin_aktif ? number_format($entry->margin_persen, 2, ',', '.').'%' : 'Nonaktif' }}</span></td>
                            <td class="num">Rp{{ number_format($entry->nilai_margin, 0, ',', '.') }}</td>
                        @endif
                        <td class="num"><strong>Rp{{ number_format($entry->total_nilai, 0, ',', '.') }}</strong></td>
                    </tr>
                @endforeach
            </tbody>
        </table>
    </div>
@else
    <p class="empty-state">Belum ada nota penjualan.</p>
@endif
