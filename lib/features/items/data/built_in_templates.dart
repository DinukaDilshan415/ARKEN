import 'package:arken/features/items/domain/item_template.dart';

/// Templates shipped with the app. Seeded on first open and refreshed on
/// every open, so updates to these definitions reach existing vaults.
/// Ids are stable and must never change.
abstract final class BuiltInTemplates {
  static const login = ItemTemplate(
    id: 'login',
    name: 'Login',
    icon: 'login',
    isBuiltIn: true,
    sortOrder: 0,
    fields: [
      TemplateField(key: 'username', label: 'Username or email'),
      TemplateField(
        key: 'password',
        label: 'Password',
        type: FieldType.password,
        sensitive: true,
      ),
      TemplateField(key: 'website', label: 'Website', type: FieldType.url),
      TemplateField(
        key: 'totpSecret',
        label: 'Two-factor secret',
        type: FieldType.totp,
        sensitive: true,
      ),
    ],
  );

  static const card = ItemTemplate(
    id: 'card',
    name: 'Card',
    icon: 'credit_card',
    isBuiltIn: true,
    sortOrder: 1,
    fields: [
      TemplateField(key: 'cardholderName', label: 'Cardholder name'),
      TemplateField(
        key: 'cardNumber',
        label: 'Card number',
        type: FieldType.cardNumber,
        required: true,
        sensitive: true,
      ),
      TemplateField(
        key: 'expiry',
        label: 'Expiry (MM/YY)',
        type: FieldType.monthYear,
        expiry: true,
      ),
      TemplateField(
        key: 'cvv',
        label: 'Security code (CVV)',
        type: FieldType.pin,
        sensitive: true,
      ),
      TemplateField(
        key: 'pin',
        label: 'PIN',
        type: FieldType.pin,
        sensitive: true,
      ),
      TemplateField(key: 'issuer', label: 'Issuing bank'),
    ],
  );

  static const bank = ItemTemplate(
    id: 'bank',
    name: 'Bank',
    icon: 'account_balance',
    isBuiltIn: true,
    sortOrder: 2,
    fields: [
      TemplateField(key: 'bankName', label: 'Bank name'),
      TemplateField(key: 'accountHolder', label: 'Account holder'),
      TemplateField(
        key: 'accountNumber',
        label: 'Account number',
        type: FieldType.number,
        required: true,
        sensitive: true,
      ),
      TemplateField(key: 'accountType', label: 'Account type'),
      TemplateField(key: 'branch', label: 'Branch'),
      TemplateField(key: 'swiftBic', label: 'SWIFT / BIC'),
      TemplateField(key: 'iban', label: 'IBAN', sensitive: true),
      TemplateField(key: 'onlineUsername', label: 'Online banking username'),
      TemplateField(
        key: 'onlinePassword',
        label: 'Online banking password',
        type: FieldType.password,
        sensitive: true,
      ),
    ],
  );

  static const identity = ItemTemplate(
    id: 'identity',
    name: 'ID / Passport',
    icon: 'badge',
    isBuiltIn: true,
    sortOrder: 3,
    fields: [
      TemplateField(key: 'documentType', label: 'Document type'),
      TemplateField(key: 'fullName', label: 'Full name'),
      TemplateField(
        key: 'documentNumber',
        label: 'Document number',
        required: true,
        sensitive: true,
      ),
      TemplateField(key: 'nationality', label: 'Nationality'),
      TemplateField(
        key: 'dateOfBirth',
        label: 'Date of birth',
        type: FieldType.date,
        sensitive: true,
      ),
      TemplateField(
        key: 'issueDate',
        label: 'Issue date',
        type: FieldType.date,
      ),
      TemplateField(
        key: 'expiryDate',
        label: 'Expiry date',
        type: FieldType.date,
        expiry: true,
      ),
      TemplateField(key: 'issuingAuthority', label: 'Issuing authority'),
    ],
  );

  static const document = ItemTemplate(
    id: 'document',
    name: 'Document',
    icon: 'description',
    isBuiltIn: true,
    sortOrder: 4,
    fields: [
      TemplateField(key: 'issuer', label: 'Issued by'),
      TemplateField(key: 'reference', label: 'Reference number'),
      TemplateField(
        key: 'issueDate',
        label: 'Issue date',
        type: FieldType.date,
      ),
      TemplateField(
        key: 'expiryDate',
        label: 'Expiry date',
        type: FieldType.date,
        expiry: true,
      ),
    ],
  );

  static const note = ItemTemplate(
    id: 'note',
    name: 'Note',
    icon: 'sticky_note',
    isBuiltIn: true,
    sortOrder: 5,
    fields: [
      TemplateField(key: 'body', label: 'Note', type: FieldType.multiline),
    ],
  );

  static const certificate = ItemTemplate(
    id: 'certificate',
    name: 'Certificate',
    icon: 'school',
    isBuiltIn: true,
    sortOrder: 6,
    fields: [
      TemplateField(key: 'qualification', label: 'Qualification'),
      TemplateField(key: 'institution', label: 'Institution'),
      TemplateField(key: 'certificateNumber', label: 'Certificate number'),
      TemplateField(key: 'studentId', label: 'Student / index number'),
      TemplateField(key: 'awardDate', label: 'Awarded', type: FieldType.date),
      TemplateField(key: 'grade', label: 'Grade / result'),
    ],
  );

  static const vehicle = ItemTemplate(
    id: 'vehicle',
    name: 'Vehicle',
    icon: 'directions_car',
    isBuiltIn: true,
    sortOrder: 7,
    fields: [
      TemplateField(key: 'makeModel', label: 'Make & model'),
      TemplateField(
        key: 'registrationNumber',
        label: 'Registration number',
        required: true,
      ),
      TemplateField(
        key: 'chassisNumber',
        label: 'Chassis / VIN',
        sensitive: true,
      ),
      TemplateField(key: 'insurer', label: 'Insurance provider'),
      TemplateField(
        key: 'insurancePolicy',
        label: 'Insurance policy number',
        sensitive: true,
      ),
      TemplateField(
        key: 'insuranceExpiry',
        label: 'Insurance expiry',
        type: FieldType.date,
        expiry: true,
      ),
      TemplateField(
        key: 'licenceExpiry',
        label: 'Revenue licence expiry',
        type: FieldType.date,
        expiry: true,
      ),
    ],
  );

  static const medical = ItemTemplate(
    id: 'medical',
    name: 'Medical',
    icon: 'medical',
    isBuiltIn: true,
    sortOrder: 8,
    fields: [
      TemplateField(key: 'patientName', label: 'Patient name'),
      TemplateField(key: 'bloodType', label: 'Blood type'),
      TemplateField(
        key: 'allergies',
        label: 'Allergies',
        type: FieldType.multiline,
        sensitive: true,
      ),
      TemplateField(
        key: 'medications',
        label: 'Medications',
        type: FieldType.multiline,
        sensitive: true,
      ),
      TemplateField(key: 'doctor', label: 'Doctor'),
      TemplateField(key: 'insurer', label: 'Health insurer'),
      TemplateField(
        key: 'policyNumber',
        label: 'Policy number',
        sensitive: true,
      ),
      TemplateField(
        key: 'policyExpiry',
        label: 'Policy expiry',
        type: FieldType.date,
        expiry: true,
      ),
      TemplateField(
        key: 'emergencyContact',
        label: 'Emergency contact',
        type: FieldType.phone,
      ),
    ],
  );

  static const wifi = ItemTemplate(
    id: 'wifi',
    name: 'Wi-Fi',
    icon: 'wifi',
    isBuiltIn: true,
    sortOrder: 9,
    fields: [
      TemplateField(
        key: 'networkName',
        label: 'Network name (SSID)',
        required: true,
      ),
      TemplateField(
        key: 'password',
        label: 'Password',
        type: FieldType.password,
        sensitive: true,
      ),
      TemplateField(key: 'security', label: 'Security (e.g. WPA2)'),
      TemplateField(key: 'location', label: 'Location'),
    ],
  );

  static const all = [
    login,
    card,
    bank,
    identity,
    document,
    note,
    certificate,
    vehicle,
    medical,
    wifi,
  ];
}
