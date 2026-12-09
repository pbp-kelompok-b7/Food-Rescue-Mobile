enum PickupRole { provider, receiver }

extension PickupRoleLabel on PickupRole {
  String get label => this == PickupRole.provider ? 'Provider' : 'Receiver';
}
