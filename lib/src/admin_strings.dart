class AdminStrings {
  final String maintenanceTitle;
  final String maintenanceDefaultBody;
  final String announcementDismiss;
  final String unlockTapsRemainingPrefix;
  final String adminRevealedToast;
  final String usersTitle;
  final String bannedLabel;
  final String activeLabel;
  final String banAction;
  final String unbanAction;
  final String roleUserLabel;
  final String roleModeratorLabel;
  final String roleAdminLabel;
  final String roleOwnerLabel;
  final String auditTitle;
  final String emptyListLabel;

  const AdminStrings({
    this.maintenanceTitle = 'Under Maintenance',
    this.maintenanceDefaultBody =
        'The app is being upgraded. Please try again shortly.',
    this.announcementDismiss = 'Dismiss',
    this.unlockTapsRemainingPrefix = 'Taps remaining',
    this.adminRevealedToast = 'Admin mode revealed',
    this.usersTitle = 'Users',
    this.bannedLabel = 'Banned',
    this.activeLabel = 'Active',
    this.banAction = 'Ban',
    this.unbanAction = 'Unban',
    this.roleUserLabel = 'User',
    this.roleModeratorLabel = 'Moderator',
    this.roleAdminLabel = 'Admin',
    this.roleOwnerLabel = 'Owner',
    this.auditTitle = 'Audit log',
    this.emptyListLabel = 'Nothing here yet',
  });

  const AdminStrings.bn({
    this.maintenanceTitle = 'রক্ষণাবেক্ষণ চলছে',
    this.maintenanceDefaultBody =
        'অ্যাপটি আপগ্রেড করা হচ্ছে। কিছুক্ষণ পরে আবার চেষ্টা করুন।',
    this.announcementDismiss = 'বন্ধ করুন',
    this.unlockTapsRemainingPrefix = 'আর ট্যাপ বাকি',
    this.adminRevealedToast = 'অ্যাডমিন মোড চালু হয়েছে',
    this.usersTitle = 'ব্যবহারকারী',
    this.bannedLabel = 'নিষিদ্ধ',
    this.activeLabel = 'সক্রিয়',
    this.banAction = 'নিষিদ্ধ করুন',
    this.unbanAction = 'নিষেধ তুলুন',
    this.roleUserLabel = 'ব্যবহারকারী',
    this.roleModeratorLabel = 'মডারেটর',
    this.roleAdminLabel = 'অ্যাডমিন',
    this.roleOwnerLabel = 'মালিক',
    this.auditTitle = 'অডিট লগ',
    this.emptyListLabel = 'এখনো কিছু নেই',
  });

  String roleLabel(String roleName) {
    switch (roleName) {
      case 'moderator':
        return roleModeratorLabel;
      case 'admin':
        return roleAdminLabel;
      case 'owner':
        return roleOwnerLabel;
      default:
        return roleUserLabel;
    }
  }
}
