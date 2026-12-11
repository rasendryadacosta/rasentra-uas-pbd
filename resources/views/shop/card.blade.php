<article class="product">
    <a class="product-link" href="{{ route('product', $product->idbarang) }}">
        @include('shop.art')
        <div class="product-intro">
            <span class="seller"><svg class="ico"><use href="#store"/></svg>{{ $product->nama_toko }}</span>
            <h3>{{ $product->nama }}</h3>
            <div class="row">
                <strong class="price">Rp{{ number_format($product->harga_jual, 0, ',', '.') }}</strong>
                @if($product->pengiriman === 'konsultasi')
                    <span class="tag custom">Jadwal</span>
                @elseif($product->stok > 0)
                    <span class="tag"><svg class="ico"><use href="#bolt"/></svg>Instan</span>
                @else
                    <span class="tag off">Habis</span>
                @endif
            </div>
        </div>
    </a>
    <div class="actions">
        @include('shop.actions', ['compact'=>true])
    </div>
</article>
