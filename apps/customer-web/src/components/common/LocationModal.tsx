import React, { useState, useEffect, useRef } from 'react';
import {
  MapPin,
  Plus,
  Home,
  Briefcase,
  HardHat,
  Search,
  Crosshair,
  ChevronRight,
  ArrowLeft,
  X,
  Loader2,
  CheckCircle2,
  AlertCircle
} from 'lucide-react';
import { Modal } from '../ui/Modal';
import { Button } from '../ui/Button';
import { useLocationStore } from '../../store/useLocationStore';
import { useAuthStore } from '../../store/useAuthStore';
import { Address, AddressType } from '@buildora/types';
import { locationService, LocationSuggestion, GeocodedLocation } from '../../services/locationService';
import { DeliveryLocationMap } from './DeliveryLocationMap';

export type AddressModalStep =
  | 'SELECT_ADDRESS'
  | 'SEARCH_LOCATION'
  | 'LOCATION_DETAILS'
  | 'MANUAL_ADDRESS';

export const LocationModal: React.FC = () => {
  const {
    isModalOpen,
    editingAddress,
    closeLocationModal,
    pincode,
    locality,
    cityName,
    selectedAddressId,
    selectSavedAddress
  } = useLocationStore();

  const { user, addresses, addAddress, updateAddress } = useAuthStore();

  // Active Wizard Step: SELECT_ADDRESS (1) | SEARCH_LOCATION (2 & 3) | LOCATION_DETAILS (4)
  const [step, setStep] = useState<AddressModalStep>('SELECT_ADDRESS');
  const [selectedAddrId, setSelectedAddrId] = useState<string>('');

  // Step 2: Search State
  const [searchQuery, setSearchQuery] = useState('');
  const [suggestions, setSuggestions] = useState<LocationSuggestion[]>([]);
  const [isSearching, setIsSearching] = useState(false);
  const [hasSearched, setHasSearched] = useState(false);
  const [providerConfigured, setProviderConfigured] = useState<boolean>(() =>
    locationService.isGoogleMapsConfigured()
  );
  const [isDetectingGps, setIsDetectingGps] = useState(false);
  const [searchError, setSearchError] = useState<string | null>(null);
  const searchInputRef = useRef<HTMLInputElement>(null);
  const searchRequestIdRef = useRef(0);

  // Step 3: Location Details & Address Form State
  const [selectedLat, setSelectedLat] = useState<number>(12.9647);
  const [selectedLng, setSelectedLng] = useState<number>(77.5113);
  const [selectedAddressText, setSelectedAddressText] = useState('');
  const [selectedLocalityText, setSelectedLocalityText] = useState('');
  const [selectedPincode, setSelectedPincode] = useState('');

  // Form Fields (Map-assisted & Manual)
  const [addrType, setAddrType] = useState<AddressType>('HOME');
  const [building, setBuilding] = useState('');
  const [apartmentName, setApartmentName] = useState('');
  const [street, setStreet] = useState('');
  const [areaLocality, setAreaLocality] = useState('');
  const [landmark, setLandmark] = useState('');
  const [city, setCity] = useState('');
  const [stateName, setStateName] = useState('');
  const [receiverName, setReceiverName] = useState('');
  const [receiverPhone, setReceiverPhone] = useState('');
  const [formError, setFormError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({});
  const [isSaving, setIsSaving] = useState(false);
  const [saveSuccessMessage, setSaveSuccessMessage] = useState<string | null>(null);

  // Synchronize state whenever modal opens or editingAddress changes
  useEffect(() => {
    if (!isModalOpen) return;
    setFormError(null);
    setFieldErrors({});
    setSearchError(null);
    setSaveSuccessMessage(null);
    setSearchQuery('');
    setSuggestions([]);
    setHasSearched(false);

    if (editingAddress) {
      setStep('MANUAL_ADDRESS');
      setAddrType(editingAddress.type || 'HOME');
      setBuilding(editingAddress.building || '');
      setApartmentName('');
      setStreet(editingAddress.street || '');
      setAreaLocality(editingAddress.area || '');
      setLandmark(editingAddress.landmark || '');
      setCity(editingAddress.city || '');
      setStateName(editingAddress.state || '');
      setSelectedPincode(editingAddress.pincode || '');
      setReceiverName(editingAddress.recipientName || user?.name || '');
      setReceiverPhone(
        (editingAddress.mobile || user?.phone || '').replace(/\D/g, '').slice(-10)
      );
      if (editingAddress.latitude && editingAddress.longitude) {
        setSelectedLat(editingAddress.latitude);
        setSelectedLng(editingAddress.longitude);
      }
      return;
    }

    const validAddrs = (addresses || []).filter(Boolean);
    if (validAddrs.length > 0) {
      setStep('SELECT_ADDRESS');
      const active =
        validAddrs.find((a) => a.id === selectedAddressId) ||
        validAddrs.find((a) => a.isDefault) ||
        validAddrs[0];
      setSelectedAddrId(active?.id || '');
    } else {
      setStep('SELECT_ADDRESS');
      setSelectedAddrId('');
    }

    setBuilding('');
    setApartmentName('');
    setStreet('');
    setAreaLocality('');
    setLandmark('');
    setCity('');
    setStateName('');
    setSelectedPincode('');
    setAddrType('HOME');
    setReceiverName(user?.name || '');
    setReceiverPhone(user?.phone ? user.phone.replace(/\D/g, '').slice(-10) : '');
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [isModalOpen, editingAddress]);

  // Handle Search Input with debounce and stale-request cancellation
  useEffect(() => {
    const trimmed = searchQuery.trim();
    if (!trimmed) {
      searchRequestIdRef.current += 1;
      setSuggestions([]);
      setIsSearching(false);
      setHasSearched(false);
      setSearchError(null);
      return;
    }

    const requestId = ++searchRequestIdRef.current;
    setIsSearching(true);
    setSearchError(null);

    const timer = setTimeout(async () => {
      try {
        const res = await locationService.searchLocationsWithStatus(trimmed);
        if (searchRequestIdRef.current !== requestId) return;
        setSuggestions(res.results);
        setProviderConfigured(res.providerConfigured);
        setSearchError(res.error || null);
        setHasSearched(true);
      } catch {
        if (searchRequestIdRef.current !== requestId) return;
        setSuggestions([]);
        setSearchError('Unable to search locations right now. You can enter your address manually.');
        setHasSearched(true);
      } finally {
        if (searchRequestIdRef.current === requestId) {
          setIsSearching(false);
        }
      }
    }, 300);

    return () => clearTimeout(timer);
  }, [searchQuery]);

  // Focus search input when navigating to SEARCH_LOCATION
  useEffect(() => {
    if (step === 'SEARCH_LOCATION') {
      setTimeout(() => {
        searchInputRef.current?.focus();
      }, 100);
    }
  }, [step]);

  // Handle Suggestion Click (transitions to Step 3: LOCATION_DETAILS)
  const handleSelectSuggestion = (suggestion: LocationSuggestion) => {
    setSelectedLat(suggestion.lat);
    setSelectedLng(suggestion.lng);
    setSelectedAddressText(suggestion.fullAddress);
    setSelectedLocalityText(suggestion.secondaryText || suggestion.locality || suggestion.area);
    setSelectedPincode(suggestion.pincode || '');
    setStreet(suggestion.mainText || '');
    setAreaLocality(suggestion.locality || suggestion.area || suggestion.secondaryText || '');
    setCity(suggestion.city || '');
    setStateName(suggestion.state || '');
    setFormError(null);
    setFieldErrors({});
    setStep('LOCATION_DETAILS');
  };

  // Handle "Use current location" button click
  const handleUseCurrentLocation = async () => {
    setIsDetectingGps(true);
    setSearchError(null);
    try {
      const result = await locationService.getCurrentPosition();
      if (result.success && result.lat && result.lng) {
        const geocoded = await locationService.reverseGeocode(result.lat, result.lng);
        setSelectedLat(result.lat);
        setSelectedLng(result.lng);
        setSelectedAddressText(geocoded.fullAddress);
        setSelectedLocalityText(geocoded.locality || `${geocoded.area}, ${geocoded.city}`);
        setSelectedPincode(geocoded.pincode || '');
        setStreet(geocoded.street || '');
        setAreaLocality(geocoded.locality || geocoded.area || geocoded.fullAddress);
        setCity(geocoded.city || '');
        setStateName(geocoded.state || '');
        setFormError(null);
        setFieldErrors({});
        setStep('LOCATION_DETAILS');
      } else {
        setSearchError(result.message || 'Unable to access your current GPS location. Please search or enter your address manually.');
      }
    } catch {
      setSearchError('Location permission denied or timed out. Please search or enter your address manually.');
    } finally {
      setIsDetectingGps(false);
    }
  };

  // Handle Map Pin Drag / Click Update
  const handleMapLocationChange = (loc: GeocodedLocation) => {
    setSelectedLat(loc.lat);
    setSelectedLng(loc.lng);
    setSelectedAddressText(loc.fullAddress);
    setSelectedLocalityText(loc.locality || `${loc.area}, ${loc.city}`);
    setSelectedPincode(loc.pincode || '');
    setStreet(loc.street || '');
    setAreaLocality(loc.locality || loc.area || loc.fullAddress);
    setCity(loc.city || '');
    setStateName(loc.state || '');
  };

  const handleOpenManualEntry = () => {
    setFormError(null);
    setFieldErrors({});
    setStep('MANUAL_ADDRESS');
  };

  // Step 3: Handle Save Address Submission (supports both Map-assisted & Manual entry)
  const handleSaveAddress = async (e: React.FormEvent) => {
    e.preventDefault();
    setFormError(null);
    const errors: Record<string, string> = {};

    const cleanName = receiverName.trim();
    if (!cleanName) {
      errors.receiverName = 'Full name is required.';
    }

    const cleanPhone = receiverPhone.replace(/\D/g, '').slice(-10);
    if (!/^[6-9]\d{9}$/.test(cleanPhone)) {
      errors.receiverPhone = 'Enter a valid 10-digit Indian mobile number starting with 6-9.';
    }

    const cleanBuilding = building.trim();
    if (!cleanBuilding) {
      errors.building = 'House / Flat / Building number is required.';
    }

    const cleanStreet = street.trim();
    if (step === 'MANUAL_ADDRESS' && !cleanStreet) {
      errors.street = 'Street / Road is required.';
    }

    const cleanArea = areaLocality.trim();
    if (!cleanArea) {
      errors.areaLocality = 'Area / Locality is required.';
    }

    const cleanCity = city.trim();
    if (!cleanCity) {
      errors.city = 'City is required.';
    }

    const cleanState = stateName.trim();
    if (!cleanState) {
      errors.stateName = 'State is required.';
    }

    const cleanPin = selectedPincode.replace(/\D/g, '').slice(-6);
    if (!/^[1-9][0-9]{5}$/.test(cleanPin)) {
      errors.selectedPincode = 'Enter a valid 6-digit Indian PIN code.';
    }

    if (Object.keys(errors).length > 0) {
      setFieldErrors(errors);
      setFormError(Object.values(errors)[0]);
      return;
    }
    setFieldErrors({});

    setIsSaving(true);
    try {
      const isFirst = !addresses || addresses.length === 0;
      const combinedBuilding = [cleanBuilding, apartmentName.trim()].filter(Boolean).join(', ');
      const resolvedStreet = cleanStreet || cleanArea.split(',')[0]?.trim() || cleanArea;
      const cleanLandmark = landmark.trim();
      const formattedFull = [
        combinedBuilding,
        resolvedStreet,
        cleanArea,
        cleanLandmark ? `Near ${cleanLandmark}` : '',
        cleanCity,
        cleanState,
        cleanPin
      ]
        .filter(Boolean)
        .join(', ');

      const newAddrPayload: Omit<Address, 'id'> = {
        type: addrType,
        recipientName: cleanName,
        mobile: cleanPhone,
        building: combinedBuilding,
        street: resolvedStreet,
        area: cleanArea,
        landmark: cleanLandmark || undefined,
        city: cleanCity,
        state: cleanState,
        pincode: cleanPin,
        isDefault: isFirst,
        isConstructionSite: addrType === 'CONSTRUCTION_SITE',
        latitude: step === 'MANUAL_ADDRESS' ? undefined : selectedLat,
        longitude: step === 'MANUAL_ADDRESS' ? undefined : selectedLng,
        fullAddress: formattedFull
      };

      if (editingAddress) {
        await updateAddress(editingAddress.id, {
          ...newAddrPayload,
          isDefault: editingAddress.isDefault,
          latitude: editingAddress.latitude,
          longitude: editingAddress.longitude,
        });
        setSaveSuccessMessage('Address updated successfully!');
        setIsSaving(false);
        setTimeout(() => {
          closeLocationModal();
          setSaveSuccessMessage(null);
        }, 350);
        return;
      }

      await addAddress(newAddrPayload);

      // Fetch the updated addresses to find the new ID or fall back to newest
      const updatedList = useAuthStore.getState().addresses;
      const newlyAdded = updatedList[updatedList.length - 1];

      if (newlyAdded?.id) {
        setSelectedAddrId(newlyAdded.id);
      }

      setSaveSuccessMessage('Address saved! Please confirm your delivery address.');
      setIsSaving(false);

      // Return to Select Delivery Address screen without auto-closing or auto-continuing checkout
      setTimeout(() => {
        setStep('SELECT_ADDRESS');
        setSaveSuccessMessage(null);
      }, 400);
    } catch {
      setIsSaving(false);
      setFormError('Unable to save address. Please try again.');
    }
  };

  // Step 4: Handle "Confirm location and continue"
  const handleConfirmLocationAndContinue = async () => {
    const validAddresses = (addresses || []).filter(Boolean);
    const targetAddr = validAddresses.find((a) => a.id === selectedAddrId) || validAddresses[0];

    if (!targetAddr) {
      // If no address saved, move to search location
      setStep('SEARCH_LOCATION');
      return;
    }

    const label =
      targetAddr.type === 'HOME'
        ? 'Home'
        : targetAddr.type === 'CONSTRUCTION_SITE'
        ? 'Project'
        : targetAddr.type === 'WORK'
        ? 'Office'
        : 'Other';

    const full =
      targetAddr.fullAddress ||
      `${targetAddr.building ? targetAddr.building + ', ' : ''}${targetAddr.area || targetAddr.street || 'Bengaluru'}, ${targetAddr.pincode}`;

    await selectSavedAddress({
      id: targetAddr.id,
      label,
      fullAddress: full,
      pincode: targetAddr.pincode,
      locality: targetAddr.area || targetAddr.street || 'Bengaluru',
      city: targetAddr.city || 'Bengaluru'
    });

    closeLocationModal();
  };

  // Address card icon selector
  const getAddressIcon = (type: AddressType) => {
    switch (type) {
      case 'HOME':
        return Home;
      case 'CONSTRUCTION_SITE':
        return HardHat;
      case 'WORK':
        return Briefcase;
      default:
        return MapPin;
    }
  };

  const getAddressLabel = (type: AddressType) => {
    switch (type) {
      case 'HOME':
        return 'Home';
      case 'CONSTRUCTION_SITE':
        return 'Project';
      case 'WORK':
        return 'Office';
      default:
        return 'Other';
    }
  };

  // Custom modal header matching reference screenshots
  const renderModalHeader = () => {
    if (step === 'SELECT_ADDRESS') {
      return (
        <div className="flex items-center justify-between px-6 py-4 border-b border-slate-100 flex-shrink-0">
          <h3 className="text-lg font-bold text-slate-900 leading-tight">Select Delivery Address</h3>
          <button
            onClick={closeLocationModal}
            className="p-1.5 -mr-1 rounded-xl text-slate-400 hover:text-slate-700 hover:bg-slate-100 transition-colors"
            aria-label="Close modal"
          >
            <X className="w-5 h-5" />
          </button>
        </div>
      );
    }

    return (
      <div className="flex items-center justify-between px-6 py-4 border-b border-slate-100 flex-shrink-0">
        <div className="flex items-center gap-3">
          <button
            type="button"
            onClick={() => {
              if (editingAddress) {
                closeLocationModal();
              } else if (step === 'LOCATION_DETAILS' || step === 'MANUAL_ADDRESS') {
                setStep('SEARCH_LOCATION');
              } else {
                setStep('SELECT_ADDRESS');
              }
            }}
            className="p-1 -ml-1 text-slate-600 hover:text-slate-900 hover:bg-slate-100 rounded-lg transition-colors"
            aria-label="Back"
          >
            <ArrowLeft className="w-5 h-5" />
          </button>
          <h3 className="text-lg font-bold text-slate-900 leading-tight">
            {editingAddress
              ? 'Edit Address Details'
              : step === 'MANUAL_ADDRESS'
              ? 'Enter Address Manually'
              : 'Add Address Details'}
          </h3>
        </div>
        <button
          onClick={closeLocationModal}
          className="p-1.5 -mr-1 rounded-xl text-slate-400 hover:text-slate-700 hover:bg-slate-100 transition-colors"
          aria-label="Close modal"
        >
          <X className="w-5 h-5" />
        </button>
      </div>
    );
  };

  return (
    <Modal
      isOpen={isModalOpen}
      onClose={closeLocationModal}
      maxWidth={step === 'LOCATION_DETAILS' ? '4xl' : 'md'}
      customHeader={renderModalHeader()}
    >
      <div className="pt-1">
        {/* ========================================================================= */}
        {/* STEP 1: SELECT DELIVERY ADDRESS MODAL (REFERENCE SCREENSHOT 1)            */}
        {/* ========================================================================= */}
        {step === 'SELECT_ADDRESS' && (
          <div className="space-y-4 animate-in fade-in duration-150">
            {saveSuccessMessage && (
              <div className="p-3 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs font-semibold flex items-center gap-2">
                <CheckCircle2 className="w-4 h-4 text-emerald-600 flex-shrink-0" />
                <span>{saveSuccessMessage}</span>
              </div>
            )}

            {/* + Add New Address Button (Green outlined/tinted button matching screenshot 1) */}
            <button
              type="button"
              onClick={() => {
                setStep('SEARCH_LOCATION');
                setSearchQuery('');
                setSuggestions([]);
                setSearchError(null);
              }}
              className="w-full py-3.5 px-4 rounded-xl border border-dashed border-emerald-600 bg-emerald-50/50 hover:bg-emerald-100/70 text-emerald-800 font-extrabold text-sm flex items-center justify-center gap-2 transition-all shadow-2xs"
            >
              <Plus className="w-4 h-4 text-emerald-700 stroke-[2.5]" />
              <span>Add new address</span>
            </button>

            {/* "or" divider with center text */}
            <div className="relative my-3">
              <div className="absolute inset-0 flex items-center">
                <div className="w-full border-t border-slate-200" />
              </div>
              <div className="relative flex justify-center text-xs">
                <span className="bg-white px-3 text-slate-500 font-semibold">or</span>
              </div>
            </div>

            {/* Saved Addresses List */}
            <div className="space-y-3 max-h-72 overflow-y-auto pr-1">
              {(addresses || []).filter(Boolean).length === 0 ? (
                <div className="text-center py-6 px-4 bg-slate-50/60 rounded-2xl border border-dashed border-slate-200">
                  <MapPin className="w-8 h-8 text-slate-300 mx-auto mb-2" />
                  <p className="text-sm font-bold text-slate-700">No saved delivery addresses yet</p>
                  <p className="text-xs text-slate-500 mt-1 max-w-xs mx-auto">
                    Add your site or home address to check 60-minute dispatch availability across Bengaluru.
                  </p>
                </div>
              ) : (
                (addresses || []).filter(Boolean).map((addr) => {
                  const isSelected = selectedAddrId === addr.id;
                  const Icon = getAddressIcon(addr.type);
                  const label = getAddressLabel(addr.type);

                  const fullText =
                    addr.fullAddress ||
                    [addr.building, addr.street, addr.area, addr.city, addr.state, addr.pincode]
                      .filter(Boolean)
                      .join(', ');

                  return (
                    <div
                      key={addr.id}
                      onClick={() => setSelectedAddrId(addr.id)}
                      className={`p-4 rounded-2xl border-2 transition-all cursor-pointer flex items-start gap-3.5 ${
                        isSelected
                          ? 'border-emerald-600 bg-white shadow-xs'
                          : 'border-slate-200 hover:border-slate-300 bg-white'
                      }`}
                    >
                      {/* Left icon container with soft background */}
                      <div className="w-12 h-12 rounded-2xl bg-amber-50 text-slate-800 flex items-center justify-center flex-shrink-0 mt-0.5 border border-amber-100">
                        <Icon className="w-5 h-5 text-slate-800" />
                      </div>

                      {/* Address Details */}
                      <div className="flex-1 min-w-0">
                        <div className="flex items-center justify-between">
                          <h4 className="font-bold text-sm text-slate-900 flex items-center gap-2">
                            {label}
                            {addr.isDefault && (
                              <span className="text-[9px] font-black bg-amber-100 text-amber-800 px-1.5 py-0.5 rounded">
                                DEFAULT
                              </span>
                            )}
                          </h4>
                        </div>

                        <p className="text-xs text-slate-600 mt-1 leading-relaxed line-clamp-2">
                          {fullText}
                        </p>
                      </div>
                    </div>
                  );
                })
              )}
            </div>

            {/* Bottom "Confirm location and continue" Primary Button */}
            <div className="pt-2">
              <Button
                variant="primary"
                size="lg"
                onClick={handleConfirmLocationAndContinue}
                className="w-full bg-amber-400 hover:bg-amber-500 active:bg-amber-600 text-slate-950 font-bold shadow-md text-sm py-3.5 rounded-2xl transition-all"
              >
                Confirm location and continue
              </Button>
            </div>
          </div>
        )}

        {/* ========================================================================= */}
        {/* STEP 2: SEARCH LOCATION MODAL (REFERENCE SCREENSHOTS 2 & 3)               */}
        {/* ========================================================================= */}
        {step === 'SEARCH_LOCATION' && (
          <div className="space-y-4 animate-in fade-in duration-150">
            {searchError && (
              <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs font-semibold flex items-center gap-2">
                <AlertCircle className="w-4 h-4 text-rose-600 flex-shrink-0" />
                <span>{searchError}</span>
              </div>
            )}

            {/* Location Search Bar with Search Icon / Clear Button */}
            <div className="relative">
              <input
                ref={searchInputRef}
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search delivery location or nearby landmark"
                className="w-full pl-4 pr-10 py-3 text-sm font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 focus:border-brand-blue-600 transition-all placeholder:text-slate-400 shadow-2xs"
              />
              <div className="absolute right-3.5 top-1/2 -translate-y-1/2 flex items-center gap-1.5 text-slate-400">
                {isSearching ? (
                  <Loader2 className="w-4 h-4 animate-spin text-brand-blue-600" />
                ) : searchQuery ? (
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery('');
                      setSuggestions([]);
                    }}
                    className="p-1 rounded-full hover:bg-slate-100 text-slate-400 hover:text-slate-600"
                  >
                    <X className="w-4 h-4" />
                  </button>
                ) : (
                  <Search className="w-4 h-4 text-slate-400" />
                )}
              </div>

              {/* Autocomplete Suggestions Dropdown */}
              {suggestions.length > 0 && (
                <div className="mt-2 border border-slate-200 rounded-xl bg-white shadow-lg overflow-hidden max-h-72 overflow-y-auto divide-y divide-slate-100 animate-in fade-in zoom-in-95 duration-150">
                  {suggestions.map((item) => (
                    <button
                      key={item.id}
                      type="button"
                      onClick={() => handleSelectSuggestion(item)}
                      className="w-full p-3 flex items-start gap-3 hover:bg-slate-50 transition-colors cursor-pointer group text-left"
                    >
                      <MapPin className="w-4 h-4 text-slate-400 group-hover:text-emerald-600 flex-shrink-0 mt-0.5 transition-colors" />
                      <div className="flex-1 min-w-0">
                        <p className="text-xs text-slate-900 leading-snug">
                          <strong className="font-bold">{item.mainText}</strong>{' '}
                          <span className="text-slate-600">{item.secondaryText}</span>
                        </p>
                      </div>
                    </button>
                  ))}

                  {providerConfigured && (
                    <div className="p-2.5 bg-slate-50/70 border-t border-slate-100 flex items-center justify-end gap-1.5 text-[10px] text-slate-400 font-medium">
                      <span>powered by</span>
                      <span className="font-bold text-slate-600">Google</span>
                    </div>
                  )}
                </div>
              )}

              {/* No Results / Missing Provider Notice */}
              {hasSearched && !isSearching && !searchError && suggestions.length === 0 && searchQuery.trim() && (
                <div className="mt-2 p-3.5 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-600 space-y-1.5">
                  <p className="font-semibold text-slate-800">
                    No matching locations found for &ldquo;{searchQuery.trim()}&rdquo;.
                  </p>
                  {!providerConfigured && (
                    <p className="text-[11px] text-amber-700">
                      Live map autocomplete is not configured (`VITE_GOOGLE_MAPS_API_KEY` missing). Please enter your address manually below.
                    </p>
                  )}
                </div>
              )}
            </div>

            {/* "Use current location" option */}
            {suggestions.length === 0 && (
              <div className="space-y-3">
                <button
                  type="button"
                  onClick={handleUseCurrentLocation}
                  disabled={isDetectingGps}
                  className="w-full border border-slate-200 hover:border-emerald-500 rounded-2xl p-4 bg-white flex items-center justify-between cursor-pointer group transition-all shadow-2xs hover:shadow-xs text-left disabled:opacity-60"
                >
                  <div className="flex items-center gap-3">
                    <div className="w-8 h-8 rounded-full bg-emerald-50 text-emerald-600 flex items-center justify-center flex-shrink-0">
                      {isDetectingGps ? (
                        <Loader2 className="w-4 h-4 animate-spin text-emerald-600" />
                      ) : (
                        <Crosshair className="w-4 h-4 text-emerald-600 group-hover:rotate-45 transition-transform" />
                      )}
                    </div>
                    <div>
                      <h4 className="text-sm font-bold text-emerald-700 group-hover:text-emerald-800">
                        Use current location
                      </h4>
                      <p className="text-xs text-slate-500 mt-0.5">
                        {isDetectingGps
                          ? 'Detecting GPS position...'
                          : 'Detect your current GPS location and review before saving'}
                      </p>
                    </div>
                  </div>
                  <ChevronRight className="w-4 h-4 text-slate-400 group-hover:translate-x-0.5 transition-transform" />
                </button>

                <button
                  type="button"
                  onClick={handleOpenManualEntry}
                  className="w-full py-3 px-4 rounded-xl border border-dashed border-brand-blue-400 bg-brand-blue-50/50 hover:bg-brand-blue-50 text-brand-blue-900 font-bold text-xs sm:text-sm flex items-center justify-center gap-2 transition-all"
                >
                  <Plus className="w-4 h-4 text-brand-blue-700" />
                  <span>Enter Address Manually</span>
                </button>
              </div>
            )}
          </div>
        )}

        {/* ========================================================================= */}
        {/* STEP 3: LOCATION SELECTION & ADDRESS DETAILS (SCREENSHOT 4)               */}
        {/* ========================================================================= */}
        {step === 'LOCATION_DETAILS' && (
          <div className="animate-in fade-in duration-150">
            {formError && (
              <div className="mb-4 p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs font-semibold flex items-center gap-2">
                <AlertCircle className="w-4 h-4 text-rose-600 flex-shrink-0" />
                <span>{formError}</span>
              </div>
            )}

            {/* Responsive 2-Panel Split Layout (Desktop: Side-by-side | Mobile: Stacked) */}
            <div className="grid grid-cols-1 md:grid-cols-12 gap-5 items-stretch">
              {/* LEFT PANEL: Interactive Map with Pin, Speech Bubble & Search Overlay */}
              <div className="md:col-span-6 lg:col-span-6 flex flex-col min-h-[300px] sm:min-h-[360px] md:min-h-[460px]">
                <DeliveryLocationMap
                  lat={selectedLat}
                  lng={selectedLng}
                  selectedAddressText={selectedAddressText}
                  localityBadgeText={selectedLocalityText}
                  onLocationChange={handleMapLocationChange}
                  onClearSearch={() => setStep('SEARCH_LOCATION')}
                  className="flex-1 w-full"
                />
              </div>

              {/* RIGHT PANEL: Address Form (Screenshot 4) */}
              <div className="md:col-span-6 lg:col-span-6 flex flex-col justify-between">
                <form onSubmit={handleSaveAddress} className="space-y-4">
                  {/* SAVE ADDRESS AS (Pills: Home, Project, Other) */}
                  <div>
                    <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-2">
                      SAVE ADDRESS AS
                    </label>
                    <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5">
                      {[
                        { type: 'HOME' as AddressType, label: 'Home', icon: Home },
                        { type: 'CONSTRUCTION_SITE' as AddressType, label: 'Project', icon: Briefcase },
                        { type: 'OTHER' as AddressType, label: 'Other', icon: MapPin }
                      ].map((item) => {
                        const isSel = addrType === item.type;
                        const Icon = item.icon;
                        return (
                          <button
                            key={item.type}
                            type="button"
                            onClick={() => setAddrType(item.type)}
                            className={`py-2.5 px-3 rounded-xl border text-xs font-bold flex items-center justify-center gap-2 transition-all ${
                              isSel
                                ? 'border-amber-400 bg-amber-100/80 text-slate-900 shadow-2xs ring-1 ring-amber-400'
                                : 'border-slate-200 hover:bg-slate-50 text-slate-600'
                            }`}
                          >
                            <Icon className="w-3.5 h-3.5" />
                            <span>{item.label}</span>
                          </button>
                        );
                      })}
                    </div>
                  </div>

                  {/* APARTMENT / HOUSE NUMBER / BUILDING NAME */}
                  <div>
                    <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                      APARTMENT/HOUSE NUMBER/BUILDING NAME
                    </label>
                    <input
                      type="text"
                      required
                      value={building}
                      onChange={(e) => setBuilding(e.target.value)}
                      placeholder="e.g. Flat 302, Sunshine Heights / Plot 89"
                      className="w-full px-3.5 py-2.5 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 focus:border-brand-blue-600"
                    />
                  </div>

                  {/* AREA / SECTOR / LOCALITY */}
                  <div>
                    <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                      AREA/SECTOR/LOCALITY
                    </label>
                    <input
                      type="text"
                      required
                      value={areaLocality}
                      onChange={(e) => setAreaLocality(e.target.value)}
                      placeholder="Kalyan Nagar, Nagarbhavi, Bengaluru, Karnataka 560072"
                      className="w-full px-3.5 py-2.5 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 focus:border-brand-blue-600 bg-slate-50/50"
                    />
                  </div>

                  {/* CITY, STATE, PIN CODE (editable) */}
                  <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5">
                    <div>
                      <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                        CITY
                      </label>
                      <input
                        type="text"
                        required
                        value={city}
                        onChange={(e) => setCity(e.target.value)}
                        placeholder="City"
                        className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                      />
                    </div>
                    <div>
                      <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                        STATE
                      </label>
                      <input
                        type="text"
                        required
                        value={stateName}
                        onChange={(e) => setStateName(e.target.value)}
                        placeholder="State"
                        className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                      />
                    </div>
                    <div>
                      <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                        PIN CODE
                      </label>
                      <input
                        type="text"
                        inputMode="numeric"
                        maxLength={6}
                        required
                        value={selectedPincode}
                        onChange={(e) => setSelectedPincode(e.target.value.replace(/\D/g, '').slice(0, 6))}
                        placeholder="6-digit PIN"
                        className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 font-mono"
                      />
                    </div>
                  </div>

                  {/* RECEIVER'S NAME */}
                  <div>
                    <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                      RECEIVER'S NAME
                    </label>
                    <input
                      type="text"
                      required
                      value={receiverName}
                      onChange={(e) => setReceiverName(e.target.value)}
                      placeholder="Full Name"
                      className="w-full px-3.5 py-2.5 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 focus:border-brand-blue-600"
                    />
                  </div>

                  {/* RECEIVER'S PHONE NUMBER */}
                  <div>
                    <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                      RECEIVER'S PHONE NUMBER
                    </label>
                    <div className="relative">
                      <input
                        type="tel"
                        required
                        maxLength={10}
                        value={receiverPhone}
                        onChange={(e) => setReceiverPhone(e.target.value.replace(/\D/g, ''))}
                        placeholder="10-digit mobile number"
                        className="w-full px-3.5 py-2.5 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 focus:border-brand-blue-600 font-mono tracking-wider"
                      />
                    </div>
                  </div>

                  {/* Save Address Button (Amber/Yellow Full Width Button) */}
                  <div className="pt-2">
                    <Button
                      type="submit"
                      variant="primary"
                      size="lg"
                      disabled={isSaving}
                      className="w-full bg-amber-400 hover:bg-amber-500 active:bg-amber-600 text-slate-950 font-bold shadow-md text-sm py-3.5 rounded-2xl transition-all"
                    >
                      {isSaving ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : 'Save Address'}
                    </Button>
                  </div>
                </form>
              </div>
            </div>
          </div>
        )}

        {/* ========================================================================= */}
        {/* STEP 4: MANUAL ADDRESS ENTRY FORM                                         */}
        {/* ========================================================================= */}
        {step === 'MANUAL_ADDRESS' && (
          <form onSubmit={handleSaveAddress} className="space-y-3.5 animate-in fade-in duration-150">
            {formError && (
              <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs font-semibold flex items-center gap-2">
                <AlertCircle className="w-4 h-4 text-rose-600 flex-shrink-0" />
                <span>{formError}</span>
              </div>
            )}

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  Full Name *
                </label>
                <input
                  type="text"
                  value={receiverName}
                  onChange={(e) => setReceiverName(e.target.value)}
                  placeholder="Enter full name"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                />
                {fieldErrors.receiverName && (
                  <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.receiverName}</p>
                )}
              </div>

              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  Mobile Number *
                </label>
                <input
                  type="tel"
                  inputMode="numeric"
                  maxLength={10}
                  value={receiverPhone}
                  onChange={(e) => setReceiverPhone(e.target.value.replace(/\D/g, '').slice(0, 10))}
                  placeholder="10-digit mobile number"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 font-mono"
                />
                {fieldErrors.receiverPhone && (
                  <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.receiverPhone}</p>
                )}
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  House / Flat / Building Number *
                </label>
                <input
                  type="text"
                  value={building}
                  onChange={(e) => setBuilding(e.target.value)}
                  placeholder="e.g. No. 18, Flat 302"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                />
                {fieldErrors.building && (
                  <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.building}</p>
                )}
              </div>

              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  Apartment / Building Name (Optional)
                </label>
                <input
                  type="text"
                  value={apartmentName}
                  onChange={(e) => setApartmentName(e.target.value)}
                  placeholder="e.g. Sunshine Heights"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                />
              </div>
            </div>

            <div>
              <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                Street / Road *
              </label>
              <input
                type="text"
                value={street}
                onChange={(e) => setStreet(e.target.value)}
                placeholder="e.g. 10th Main Road, Outer Ring Road"
                className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
              />
              {fieldErrors.street && (
                <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.street}</p>
              )}
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  Area / Locality *
                </label>
                <input
                  type="text"
                  value={areaLocality}
                  onChange={(e) => setAreaLocality(e.target.value)}
                  placeholder="e.g. Nagarabhavi 2nd Stage"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                />
                {fieldErrors.areaLocality && (
                  <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.areaLocality}</p>
                )}
              </div>

              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  Landmark (Optional)
                </label>
                <input
                  type="text"
                  value={landmark}
                  onChange={(e) => setLandmark(e.target.value)}
                  placeholder="e.g. Near BDA Complex"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                />
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  City *
                </label>
                <input
                  type="text"
                  value={city}
                  onChange={(e) => setCity(e.target.value)}
                  placeholder="e.g. Bengaluru"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                />
                {fieldErrors.city && (
                  <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.city}</p>
                )}
              </div>

              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  State *
                </label>
                <input
                  type="text"
                  value={stateName}
                  onChange={(e) => setStateName(e.target.value)}
                  placeholder="e.g. Karnataka"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600"
                />
                {fieldErrors.stateName && (
                  <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.stateName}</p>
                )}
              </div>

              <div>
                <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1">
                  PIN Code *
                </label>
                <input
                  type="text"
                  inputMode="numeric"
                  maxLength={6}
                  value={selectedPincode}
                  onChange={(e) => setSelectedPincode(e.target.value.replace(/\D/g, '').slice(0, 6))}
                  placeholder="6-digit PIN"
                  className="w-full px-3 py-2 text-xs font-medium border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-600 font-mono"
                />
                {fieldErrors.selectedPincode && (
                  <p className="text-[11px] text-rose-600 mt-1">{fieldErrors.selectedPincode}</p>
                )}
              </div>
            </div>

            <div>
              <label className="block text-[11px] font-bold text-slate-600 uppercase tracking-wider mb-1.5">
                Address Type
              </label>
              <div className="grid grid-cols-3 gap-2.5">
                {[
                  { type: 'HOME' as AddressType, label: 'Home', icon: Home },
                  { type: 'WORK' as AddressType, label: 'Work', icon: Briefcase },
                  { type: 'OTHER' as AddressType, label: 'Other', icon: MapPin }
                ].map((item) => {
                  const isSel = addrType === item.type;
                  const Icon = item.icon;
                  return (
                    <button
                      key={item.type}
                      type="button"
                      onClick={() => setAddrType(item.type)}
                      className={`py-2 px-3 rounded-xl border text-xs font-bold flex items-center justify-center gap-1.5 transition-all ${
                        isSel
                          ? 'border-amber-400 bg-amber-100/80 text-slate-900 shadow-2xs ring-1 ring-amber-400'
                          : 'border-slate-200 hover:bg-slate-50 text-slate-600'
                      }`}
                    >
                      <Icon className="w-3.5 h-3.5" />
                      <span>{item.label}</span>
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="pt-2">
              <Button
                type="submit"
                variant="primary"
                size="lg"
                disabled={isSaving}
                className="w-full bg-amber-400 hover:bg-amber-500 active:bg-amber-600 text-slate-950 font-bold shadow-md text-sm py-3 rounded-2xl transition-all"
              >
                {isSaving ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : 'Save Address'}
              </Button>
            </div>
          </form>
        )}
      </div>
    </Modal>
  );
};
