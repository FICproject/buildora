import React from 'react';
import { PageHeader } from '../components/ui';
import { WarehousesSectionPanel } from '../components/WarehouseAndMovementsSection';

export const InventoryPage: React.FC<{ defaultTab?: 'INVENTORY' | 'WAREHOUSES' }> = () => {
  return (
    <div className="space-y-5">
      <PageHeader
        title="Warehouse Management"
        description="Manage fulfillment hubs, serviceable pincodes & warehouse-level stock allocations."
      />
      <WarehousesSectionPanel />
    </div>
  );
};
