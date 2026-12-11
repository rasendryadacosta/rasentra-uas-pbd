@if($product->pengiriman === 'konsultasi')
    @php($wa = preg_replace('/\D/', '', (string)$product->whatsapp))
    <a class="btn outline" target="_blank" rel="noopener noreferrer" href="https://wa.me/{{ $wa }}?text={{ rawurlencode('Halo '.$product->nama_toko.', saya ingin menanyakan jadwal untuk '.$product->nama.' di Rasentra.') }}"><svg class="ico"><use href="#chat"/></svg>Tanya jadwal</a>
@elseif($product->stok > 0)
    <form action="{{ route('cart.add', $product->idbarang) }}" method="post">
        @csrf
        <button class="btn outline" aria-label="Tambah {{ $product->nama }} ke keranjang" title="Tambah ke keranjang"><svg class="ico"><use href="#cart"/></svg>@if(!$compact)Tambah ke keranjang @endif</button>
    </form>
    <a class="btn" href="{{ route('checkout', ['beli'=>$product->idbarang]) }}">Beli sekarang</a>
@else
    <button class="btn" disabled>Stok habis</button>
@endif
