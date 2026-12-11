@foreach($items as $product)
    <article class="item">
        <a class="thumb" href="{{ route('product', $product->idbarang) }}" aria-label="{{ $product->nama }}">@include('shop.art')</a>
        <div>
            <span class="seller">{{ $product->nama_toko }}</span>
            <h3><a href="{{ route('product', $product->idbarang) }}">{{ $product->nama }}</a></h3>
            <span class="muted">{{ $product->jumlah }} × Rp{{ number_format($product->harga_jual, 0, ',', '.') }}</span>
        </div>
        <div class="item-end">
            <strong>Rp{{ number_format($product->subtotal, 0, ',', '.') }}</strong>
            @if($change)
                <form class="stepper" action="{{ route('cart.update', $product->idbarang) }}" method="post">
                    @csrf @method('PATCH')
                    <button class="remove" name="jumlah" value="0" aria-label="Hapus {{ $product->nama }}"><svg class="ico"><use href="#delete"/></svg></button>
                    <button name="jumlah" value="{{ $product->jumlah - 1 }}" aria-label="Kurangi jumlah {{ $product->nama }}" @disabled($product->jumlah <= 1)>−</button>
                    <span>{{ $product->jumlah }}</span>
                    <button name="jumlah" value="{{ $product->jumlah + 1 }}" aria-label="Tambah jumlah {{ $product->nama }}" @disabled($product->jumlah >= $product->stok)>+</button>
                </form>
            @endif
        </div>
    </article>
@endforeach
