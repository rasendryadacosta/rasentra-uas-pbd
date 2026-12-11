{{-- Kita kirim semua baris dalam satu form supaya server bisa memproses satu nota utuh. --}}
@php
    $oldLines = old($name);
    $firstLines = is_array($oldLines) && $oldLines !== [] ? $oldLines : [[]];
@endphp
<div class="form-lines" data-lines>
    @foreach($firstLines as $item)
        @include('staff.partials.item-row', ['item' => (array) $item, 'index' => $loop->index])
    @endforeach
</div>
<template data-line-template>
    @include('staff.partials.item-row', ['item' => [], 'index' => 0])
</template>
<div class="form-actions"><button class="button secondary" type="button" data-add-line>+ Tambah baris</button></div>
@once
@push('scripts')
<script>
    // Kita nomori ulang baris pas item ditambah atau dihapus supaya data nota tetap rapi.
    for (const form of document.querySelectorAll('[data-line-form]')) {
        const lines = form.querySelector('[data-lines]');
        const template = form.querySelector('[data-line-template]');
        const parentSelect = form.querySelector('[data-receipt-filter]');
        if (!lines || !template) continue;

        function sync() {
            const rows = [...lines.querySelectorAll('[data-line]')];
            rows.forEach((row, index) => {
                for (const field of row.querySelectorAll('[data-item-field]')) {
                    field.name = 'items[' + index + '][' + field.dataset.itemField + ']';
                }
                row.querySelector('[data-remove-line]').hidden = rows.length === 1;
                if (!parentSelect) return;
                const select = row.querySelector('[data-detail-select]');
                const selected = select.selectedOptions[0];
                for (const option of select.options) {
                    if (!option.dataset.receipt) continue;
                    option.disabled = option.dataset.receipt !== parentSelect.value;
                    option.hidden = option.disabled;
                }
                if (selected && selected.disabled) select.value = '';
            });
        }

        form.querySelector('[data-add-line]').addEventListener('click', () => {
            if (lines.children.length >= 30) return;
            lines.append(template.content.cloneNode(true));
            sync();
            lines.lastElementChild.querySelector('[data-item-field]').focus();
        });
        lines.addEventListener('click', event => {
            const button = event.target.closest('[data-remove-line]');
            if (button && lines.children.length > 1) {
                button.closest('[data-line]').remove();
                sync();
            }
        });
        if (parentSelect) parentSelect.addEventListener('change', sync);
        sync();
    }
</script>
@endpush
@endonce
