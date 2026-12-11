@php
    $restore = old('scope') === $scope;
    $enabled = $restore ? (bool) old('margin_aktif', false) : (bool) ($policy->status ?? false);
    $rate = $restore ? old('margin_persen') : ($policy->persen ?? 0);
@endphp
<div class="margin-row">
    <input type="hidden" name="scope" value="{{ $scope }}">
    <input type="hidden" name="margin_aktif" value="0">
    <label class="switch-label">
        <input type="checkbox" role="switch" name="margin_aktif" value="1" data-margin-switch @checked($enabled)>
        <span>{{ $label }}<small data-toggle-state>{{ $enabled ? 'Aktif' : 'Nonaktif' }}</small></span>
    </label>
    <label class="field"><span>Persentase (%)</span>
        <input type="number" min="0" max="100" step="0.01" name="margin_persen" required value="{{ $rate }}">
    </label>
</div>
