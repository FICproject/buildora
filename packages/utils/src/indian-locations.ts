export interface CityLocationConfig {
  name: string;
  multiplier: number;
  district?: string;
  isFallbackRate?: boolean;
}

export interface StateLocationConfig {
  state: string;
  type?: 'STATE' | 'UT';
  cities: CityLocationConfig[];
}

export const DEFAULT_REGIONAL_MULTIPLIER = 1.0;

const baseCity = (name: string, district?: string): CityLocationConfig => ({
  name,
  district: district || name,
  multiplier: DEFAULT_REGIONAL_MULTIPLIER,
  isFallbackRate: true
});

export const SUPPORTED_INDIAN_LOCATIONS: StateLocationConfig[] = [
  {
    state: 'Andhra Pradesh',
    type: 'STATE',
    cities: [
      { name: 'Visakhapatnam', multiplier: 0.98, isFallbackRate: false },
      { name: 'Vijayawada', multiplier: 0.96, isFallbackRate: false },
      { name: 'Guntur', multiplier: 0.93, isFallbackRate: false },
      { name: 'Tirupati', multiplier: 0.94, isFallbackRate: false },
      baseCity('Amaravati', 'Guntur'),
      baseCity('Anantapur'),
      baseCity('Chittoor'),
      baseCity('Eluru'),
      baseCity('Kadapa'),
      baseCity('Kakinada'),
      baseCity('Kurnool'),
      baseCity('Machilipatnam', 'Krishna'),
      baseCity('Nellore'),
      baseCity('Ongole', 'Prakasam'),
      baseCity('Rajahmundry', 'East Godavari'),
      baseCity('Srikakulam'),
      baseCity('Vizianagaram')
    ]
  },
  {
    state: 'Arunachal Pradesh',
    type: 'STATE',
    cities: [
      baseCity('Itanagar', 'Papum Pare'),
      baseCity('Naharlagun', 'Papum Pare'),
      baseCity('Pasighat', 'East Siang'),
      baseCity('Tawang'),
      baseCity('Ziro', 'Lower Subansiri'),
      baseCity('Bomdila', 'West Kameng'),
      baseCity('Tezu', 'Lohit')
    ]
  },
  {
    state: 'Assam',
    type: 'STATE',
    cities: [
      baseCity('Guwahati', 'Kamrup Metropolitan'),
      baseCity('Silchar', 'Cachar'),
      baseCity('Dibrugarh'),
      baseCity('Jorhat'),
      baseCity('Nagaon'),
      baseCity('Tinsukia'),
      baseCity('Tezpur', 'Sonitpur'),
      baseCity('Bongaigaon'),
      baseCity('Sivasagar')
    ]
  },
  {
    state: 'Bihar',
    type: 'STATE',
    cities: [
      baseCity('Patna'),
      baseCity('Gaya'),
      baseCity('Bhagalpur'),
      baseCity('Muzaffarpur'),
      baseCity('Darbhanga'),
      baseCity('Purnia'),
      baseCity('Arrah', 'Bhojpur'),
      baseCity('Begusarai'),
      baseCity('Katihar'),
      baseCity('Munger'),
      baseCity('Chapra', 'Saran'),
      baseCity('Samastipur')
    ]
  },
  {
    state: 'Chhattisgarh',
    type: 'STATE',
    cities: [
      baseCity('Raipur'),
      baseCity('Bhilai', 'Durg'),
      baseCity('Bilaspur'),
      baseCity('Korba'),
      baseCity('Durg'),
      baseCity('Rajnandgaon'),
      baseCity('Raigarh'),
      baseCity('Jagdalpur', 'Bastar'),
      baseCity('Ambikapur', 'Surguja')
    ]
  },
  {
    state: 'Goa',
    type: 'STATE',
    cities: [
      { name: 'Panaji', multiplier: 1.08, isFallbackRate: false },
      { name: 'Margao', multiplier: 1.04, isFallbackRate: false },
      baseCity('Vasco da Gama', 'South Goa'),
      baseCity('Mapusa', 'North Goa'),
      baseCity('Ponda', 'North Goa')
    ]
  },
  {
    state: 'Gujarat',
    type: 'STATE',
    cities: [
      { name: 'Ahmedabad', multiplier: 0.96, isFallbackRate: false },
      { name: 'Surat', multiplier: 0.98, isFallbackRate: false },
      { name: 'Vadodara', multiplier: 0.94, isFallbackRate: false },
      { name: 'Rajkot', multiplier: 0.92, isFallbackRate: false },
      baseCity('Gandhinagar'),
      baseCity('Bhavnagar'),
      baseCity('Jamnagar'),
      baseCity('Junagadh'),
      baseCity('Anand'),
      baseCity('Navsari'),
      baseCity('Morbi'),
      baseCity('Nadiad', 'Kheda'),
      baseCity('Mehsana'),
      baseCity('Bharuch'),
      baseCity('Vapi', 'Valsad'),
      baseCity('Bhuj', 'Kutch')
    ]
  },
  {
    state: 'Haryana',
    type: 'STATE',
    cities: [
      { name: 'Gurugram', multiplier: 1.12, isFallbackRate: false },
      { name: 'Faridabad', multiplier: 1.05, isFallbackRate: false },
      baseCity('Chandigarh'),
      baseCity('Panipat'),
      baseCity('Ambala'),
      baseCity('Karnal'),
      baseCity('Hisar'),
      baseCity('Rohtak'),
      baseCity('Sonipat'),
      baseCity('Panchkula'),
      baseCity('Yamunanagar'),
      baseCity('Rewari'),
      baseCity('Kurukshetra')
    ]
  },
  {
    state: 'Himachal Pradesh',
    type: 'STATE',
    cities: [
      baseCity('Shimla'),
      baseCity('Dharamshala', 'Kangra'),
      baseCity('Solan'),
      baseCity('Mandi'),
      baseCity('Kullu'),
      baseCity('Manali', 'Kullu'),
      baseCity('Hamirpur'),
      baseCity('Una'),
      baseCity('Bilaspur'),
      baseCity('Chamba')
    ]
  },
  {
    state: 'Jharkhand',
    type: 'STATE',
    cities: [
      baseCity('Ranchi'),
      baseCity('Jamshedpur', 'East Singhbhum'),
      baseCity('Dhanbad'),
      baseCity('Bokaro Steel City', 'Bokaro'),
      baseCity('Deoghar'),
      baseCity('Hazaribagh'),
      baseCity('Giridih'),
      baseCity('Ramgarh')
    ]
  },
  {
    state: 'Karnataka',
    type: 'STATE',
    cities: [
      { name: 'Bengaluru', multiplier: 1.0, isFallbackRate: false },
      { name: 'Mysuru', multiplier: 0.94, isFallbackRate: false },
      { name: 'Hubballi-Dharwad', multiplier: 0.91, isFallbackRate: false },
      { name: 'Mangaluru', multiplier: 0.97, isFallbackRate: false },
      { name: 'Belagavi', multiplier: 0.9, isFallbackRate: false },
      baseCity('Kalaburagi'),
      baseCity('Davanagere'),
      baseCity('Ballari'),
      baseCity('Vijayapura'),
      baseCity('Shivamogga'),
      baseCity('Tumakuru'),
      baseCity('Raichur'),
      baseCity('Bidar'),
      baseCity('Udupi'),
      baseCity('Hassan'),
      baseCity('Mandya'),
      baseCity('Kolar'),
      baseCity('Chikkamagaluru'),
      baseCity('Chitradurga'),
      baseCity('Bagalkot'),
      baseCity('Gadag'),
      baseCity('Haveri'),
      baseCity('Karwar', 'Uttara Kannada'),
      baseCity('Madikeri', 'Kodagu')
    ]
  },
  {
    state: 'Kerala',
    type: 'STATE',
    cities: [
      { name: 'Kochi', multiplier: 1.06, isFallbackRate: false },
      { name: 'Thiruvananthapuram', multiplier: 1.02, isFallbackRate: false },
      { name: 'Kozhikode', multiplier: 0.99, isFallbackRate: false },
      { name: 'Thrissur', multiplier: 0.98, isFallbackRate: false },
      baseCity('Kollam'),
      baseCity('Alappuzha'),
      baseCity('Palakkad'),
      baseCity('Malappuram'),
      baseCity('Kannur'),
      baseCity('Kottayam'),
      baseCity('Kasaragod'),
      baseCity('Pathanamthitta'),
      baseCity('Idukki'),
      baseCity('Kalpetta', 'Wayanad')
    ]
  },
  {
    state: 'Madhya Pradesh',
    type: 'STATE',
    cities: [
      baseCity('Indore'),
      baseCity('Bhopal'),
      baseCity('Jabalpur'),
      baseCity('Gwalior'),
      baseCity('Ujjain'),
      baseCity('Sagar'),
      baseCity('Dewas'),
      baseCity('Satna'),
      baseCity('Ratlam'),
      baseCity('Rewa'),
      baseCity('Katni'),
      baseCity('Singrauli')
    ]
  },
  {
    state: 'Maharashtra',
    type: 'STATE',
    cities: [
      { name: 'Mumbai', multiplier: 1.15, isFallbackRate: false },
      { name: 'Pune', multiplier: 1.05, isFallbackRate: false },
      { name: 'Nagpur', multiplier: 0.95, isFallbackRate: false },
      { name: 'Thane', multiplier: 1.12, isFallbackRate: false },
      { name: 'Nashik', multiplier: 0.93, isFallbackRate: false },
      baseCity('Navi Mumbai', 'Thane'),
      baseCity('Chhatrapati Sambhajinagar'),
      baseCity('Solapur'),
      baseCity('Kolhapur'),
      baseCity('Amravati'),
      baseCity('Nanded'),
      baseCity('Sangli'),
      baseCity('Jalgaon'),
      baseCity('Akola'),
      baseCity('Latur'),
      baseCity('Dhule'),
      baseCity('Ahmednagar'),
      baseCity('Chandrapur'),
      baseCity('Satara'),
      baseCity('Ratnagiri')
    ]
  },
  {
    state: 'Manipur',
    type: 'STATE',
    cities: [
      baseCity('Imphal', 'Imphal West'),
      baseCity('Thoubal'),
      baseCity('Bishnupur'),
      baseCity('Churachandpur'),
      baseCity('Ukhrul')
    ]
  },
  {
    state: 'Meghalaya',
    type: 'STATE',
    cities: [
      baseCity('Shillong', 'East Khasi Hills'),
      baseCity('Tura', 'West Garo Hills'),
      baseCity('Jowai', 'West Jaintia Hills'),
      baseCity('Nongstoin', 'West Khasi Hills')
    ]
  },
  {
    state: 'Mizoram',
    type: 'STATE',
    cities: [
      baseCity('Aizawl'),
      baseCity('Lunglei'),
      baseCity('Champhai'),
      baseCity('Serchhip')
    ]
  },
  {
    state: 'Nagaland',
    type: 'STATE',
    cities: [
      baseCity('Kohima'),
      baseCity('Dimapur'),
      baseCity('Mokokchung'),
      baseCity('Tuensang'),
      baseCity('Wokha')
    ]
  },
  {
    state: 'Odisha',
    type: 'STATE',
    cities: [
      baseCity('Bhubaneswar', 'Khordha'),
      baseCity('Cuttack'),
      baseCity('Rourkela', 'Sundargarh'),
      baseCity('Berhampur', 'Ganjam'),
      baseCity('Sambalpur'),
      baseCity('Puri'),
      baseCity('Balasore'),
      baseCity('Jharsuguda'),
      baseCity('Baripada', 'Mayurbhanj')
    ]
  },
  {
    state: 'Punjab',
    type: 'STATE',
    cities: [
      { name: 'Ludhiana', multiplier: 0.96, isFallbackRate: false },
      { name: 'Amritsar', multiplier: 0.94, isFallbackRate: false },
      baseCity('Jalandhar'),
      baseCity('Patiala'),
      baseCity('Bathinda'),
      baseCity('Mohali', 'SAS Nagar'),
      baseCity('Pathankot'),
      baseCity('Hoshiarpur'),
      baseCity('Moga'),
      baseCity('Firozpur')
    ]
  },
  {
    state: 'Rajasthan',
    type: 'STATE',
    cities: [
      { name: 'Jaipur', multiplier: 0.96, isFallbackRate: false },
      { name: 'Jodhpur', multiplier: 0.93, isFallbackRate: false },
      { name: 'Udaipur', multiplier: 0.94, isFallbackRate: false },
      baseCity('Kota'),
      baseCity('Bikaner'),
      baseCity('Ajmer'),
      baseCity('Bhilwara'),
      baseCity('Alwar'),
      baseCity('Sikar'),
      baseCity('Bharatpur'),
      baseCity('Pali'),
      baseCity('Sri Ganganagar')
    ]
  },
  {
    state: 'Sikkim',
    type: 'STATE',
    cities: [
      baseCity('Gangtok', 'East Sikkim'),
      baseCity('Namchi', 'South Sikkim'),
      baseCity('Gyalshing', 'West Sikkim'),
      baseCity('Mangan', 'North Sikkim')
    ]
  },
  {
    state: 'Tamil Nadu',
    type: 'STATE',
    cities: [
      { name: 'Chennai', multiplier: 1.04, isFallbackRate: false },
      { name: 'Coimbatore', multiplier: 0.98, isFallbackRate: false },
      { name: 'Madurai', multiplier: 0.92, isFallbackRate: false },
      { name: 'Tiruchirappalli', multiplier: 0.91, isFallbackRate: false },
      { name: 'Salem', multiplier: 0.9, isFallbackRate: false },
      baseCity('Tirunelveli'),
      baseCity('Tiruppur'),
      baseCity('Erode'),
      baseCity('Vellore'),
      baseCity('Thoothukudi'),
      baseCity('Thanjavur'),
      baseCity('Dindigul'),
      baseCity('Hosur', 'Krishnagiri'),
      baseCity('Nagercoil', 'Kanyakumari'),
      baseCity('Kanchipuram'),
      baseCity('Chengalpattu'),
      baseCity('Cuddalore'),
      baseCity('Karur'),
      baseCity('Sivakasi', 'Virudhunagar'),
      baseCity('Kumbakonam', 'Thanjavur'),
      baseCity('Namakkal'),
      baseCity('Pudukkottai'),
      baseCity('Krishnagiri'),
      baseCity('Dharmapuri'),
      baseCity('Villupuram'),
      baseCity('Tiruvannamalai'),
      baseCity('Nagapattinam'),
      baseCity('Ramanathapuram'),
      baseCity('Ooty (Udhagamandalam)', 'Nilgiris'),
      baseCity('Ranipet'),
      baseCity('Tenkasi'),
      baseCity('Virudhunagar')
    ]
  },
  {
    state: 'Telangana',
    type: 'STATE',
    cities: [
      { name: 'Hyderabad', multiplier: 1.02, isFallbackRate: false },
      { name: 'Warangal', multiplier: 0.93, isFallbackRate: false },
      { name: 'Nizamabad', multiplier: 0.9, isFallbackRate: false },
      { name: 'Karimnagar', multiplier: 0.91, isFallbackRate: false },
      baseCity('Khammam'),
      baseCity('Ramagundam', 'Peddapalli'),
      baseCity('Mahabubnagar'),
      baseCity('Nalgonda'),
      baseCity('Adilabad'),
      baseCity('Siddipet'),
      baseCity('Suryapet')
    ]
  },
  {
    state: 'Tripura',
    type: 'STATE',
    cities: [
      baseCity('Agartala', 'West Tripura'),
      baseCity('Udaipur', 'Gomati'),
      baseCity('Dharmanagar', 'North Tripura'),
      baseCity('Kailashahar', 'Unakoti')
    ]
  },
  {
    state: 'Uttar Pradesh',
    type: 'STATE',
    cities: [
      { name: 'Noida', multiplier: 1.08, isFallbackRate: false },
      { name: 'Ghaziabad', multiplier: 1.04, isFallbackRate: false },
      baseCity('Lucknow'),
      baseCity('Kanpur'),
      baseCity('Agra'),
      baseCity('Varanasi'),
      baseCity('Prayagraj'),
      baseCity('Meerut'),
      baseCity('Bareilly'),
      baseCity('Aligarh'),
      baseCity('Moradabad'),
      baseCity('Gorakhpur'),
      baseCity('Saharanpur'),
      baseCity('Jhansi'),
      baseCity('Mathura'),
      baseCity('Ayodhya'),
      baseCity('Greater Noida', 'Gautam Buddha Nagar')
    ]
  },
  {
    state: 'Uttarakhand',
    type: 'STATE',
    cities: [
      baseCity('Dehradun'),
      baseCity('Haridwar'),
      baseCity('Haldwani', 'Nainital'),
      baseCity('Roorkee', 'Haridwar'),
      baseCity('Rudrapur', 'Udham Singh Nagar'),
      baseCity('Rishikesh', 'Dehradun'),
      baseCity('Nainital'),
      baseCity('Kashipur', 'Udham Singh Nagar')
    ]
  },
  {
    state: 'West Bengal',
    type: 'STATE',
    cities: [
      { name: 'Kolkata', multiplier: 0.98, isFallbackRate: false },
      { name: 'Siliguri', multiplier: 0.93, isFallbackRate: false },
      { name: 'Howrah', multiplier: 0.96, isFallbackRate: false },
      baseCity('Durgapur', 'Paschim Bardhaman'),
      baseCity('Asansol', 'Paschim Bardhaman'),
      baseCity('Kharagpur', 'Paschim Medinipur'),
      baseCity('Bardhaman', 'Purba Bardhaman'),
      baseCity('Malda'),
      baseCity('Baharampur', 'Murshidabad'),
      baseCity('Haldia', 'Purba Medinipur'),
      baseCity('Darjeeling')
    ]
  },
  // 8 Union Territories
  {
    state: 'Andaman and Nicobar Islands',
    type: 'UT',
    cities: [
      baseCity('Port Blair', 'South Andaman'),
      baseCity('Diglipur', 'North and Middle Andaman'),
      baseCity('Car Nicobar', 'Nicobar')
    ]
  },
  {
    state: 'Chandigarh',
    type: 'UT',
    cities: [
      { name: 'Chandigarh', multiplier: 1.06, isFallbackRate: false }
    ]
  },
  {
    state: 'Dadra and Nagar Haveli and Daman and Diu',
    type: 'UT',
    cities: [
      baseCity('Daman'),
      baseCity('Diu'),
      baseCity('Silvassa', 'Dadra and Nagar Haveli')
    ]
  },
  {
    state: 'Delhi',
    type: 'UT',
    cities: [
      { name: 'New Delhi', multiplier: 1.1, isFallbackRate: false },
      baseCity('Central Delhi'),
      baseCity('South Delhi'),
      baseCity('North Delhi'),
      baseCity('East Delhi'),
      baseCity('West Delhi'),
      baseCity('Dwarka', 'South West Delhi'),
      baseCity('Rohini', 'North West Delhi')
    ]
  },
  {
    state: 'Jammu and Kashmir',
    type: 'UT',
    cities: [
      baseCity('Srinagar'),
      baseCity('Jammu'),
      baseCity('Anantnag'),
      baseCity('Baramulla'),
      baseCity('Udhampur'),
      baseCity('Kathua')
    ]
  },
  {
    state: 'Ladakh',
    type: 'UT',
    cities: [
      baseCity('Leh'),
      baseCity('Kargil')
    ]
  },
  {
    state: 'Lakshadweep',
    type: 'UT',
    cities: [
      baseCity('Kavaratti'),
      baseCity('Agatti'),
      baseCity('Minicoy')
    ]
  },
  {
    state: 'Puducherry',
    type: 'UT',
    cities: [
      baseCity('Puducherry'),
      baseCity('Karaikal'),
      baseCity('Mahe'),
      baseCity('Yanam')
    ]
  }
];

export function resolveIndianLocationConfig(
  stateName: string,
  cityName: string
): { stateConfig?: StateLocationConfig; cityConfig?: CityLocationConfig; multiplier: number; isFallbackRate: boolean } {
  const normalizedState = (stateName || '').trim().toLowerCase();
  const normalizedCity = (cityName || '').trim().toLowerCase();

  const aliasState =
    normalizedState === 'delhi ncr'
      ? 'delhi'
      : normalizedState === 'punjab & chandigarh'
      ? 'punjab'
      : normalizedState;

  const stateConfig =
    SUPPORTED_INDIAN_LOCATIONS.find((s) => s.state.toLowerCase() === aliasState) ||
    SUPPORTED_INDIAN_LOCATIONS.find((s) =>
      s.cities.some((c) => c.name.toLowerCase() === normalizedCity)
    );

  const cityConfig = stateConfig?.cities.find((c) => c.name.toLowerCase() === normalizedCity);

  if (cityConfig) {
    return {
      stateConfig,
      cityConfig,
      multiplier: cityConfig.multiplier,
      isFallbackRate: Boolean(cityConfig.isFallbackRate)
    };
  }

  return {
    stateConfig,
    cityConfig: undefined,
    multiplier: DEFAULT_REGIONAL_MULTIPLIER,
    isFallbackRate: true
  };
}
