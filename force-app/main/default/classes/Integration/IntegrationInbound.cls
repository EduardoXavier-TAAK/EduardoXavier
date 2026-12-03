@RestResource(urlMapping='/totvs/*')
global with sharing class IntegrationInbound {
    
    @HttpPost
    global static void orderInbound() {
        Boolean hasAnyErrors = false;
        String errorMessage = '';
        String payloadOut = '';
        List<String> externalIdList = new List<String>();
        Order orderRecord = new Order();
        
        RestRequest request = RestContext.request;
        RestResponse response = RestContext.response;
        
        String payloadIn = request.requestBody.toString();
        Savepoint savepoint;
        
        try{
            Map<String, Object> orderPayload = (Map<String, Object>) JSON.deserializeUntyped(payloadIn);
            
            if (orderRecord.ExternalId__c != null) externalIdList.add(String.valueOf(orderRecord.ExternalId__c));
            
            Object orderItemsValue = orderPayload.remove('OrderItems');
            
            if (orderItemsValue instanceof String) orderItemsValue = JSON.deserializeUntyped((String) orderItemsValue);
            
            orderRecord = (Order) JSON.deserialize(JSON.serialize(orderPayload), Order.class);
            
            savepoint = Database.setSavepoint();
            upsert orderRecord ExternalId__c;
            
            insertOrderItem(orderItemsValue, orderRecord);
            
        } catch (Exception e) {
            if (savepoint != null) {
                Database.rollback(savepoint);
                orderRecord.Id = null;
            }
            
            hasAnyErrors = true;
            errorMessage = e.getMessage();
            System.debug('Erro ao processar o pedido => ' + e.getMessage());
        }
        
        Integer statusCode = hasAnyErrors ? 500 : 200;
        response.statusCode = statusCode;
        
        payloadOut = JSON.serialize(new Map<String, Object>{
            'ErrorMessage' => errorMessage,
            'status' => hasAnyErrors ? 'Erro' : 'Sucesso',
            'statusCode' => statusCode
        });
        
        response.responseBody = Blob.valueOf(payloadOut);
        response.addHeader('Content-Type', 'application/json');
        
        if (orderRecord.Id != null) {
            List<IntegrationLog__c> relatedLogs = [
                SELECT Id
                FROM IntegrationLog__c
                WHERE Order__c = :orderRecord.Id
                ORDER BY CreatedDate DESC
                LIMIT 2
            ];
            
            if (relatedLogs.size() > 1) delete relatedLogs[0];
        
        }
        
        String sPayloadOut = JSON.serialize(payloadOut);

        IntegrationLog.createLog(
            'Order'  + ' - ' + System.now().format('yyyy-MM-dd HH:mm:ss'),
            externalIdList,
            'Inbound',
            payloadIn,
            sPayloadOut,
            errorMessage,
            request.requestURI,
            response.statusCode,
            hasAnyErrors,
            false,
            orderRecord.Id
        );
        
    }
    
    private static void insertOrderItem(Object orderItemListValue, Order orderRecord) {
        
        List<OrderItem> orderItemsFinal = new List<OrderItem>();
        
        if (orderItemListValue instanceof List<Object>) {
            
            for (Object orderItemValue : (List<Object>) orderItemListValue) {
                
                Map<String, Object> orderItemMap = (Map<String, Object>) orderItemValue;
                
                if (orderItemMap.containsKey('OrderItem')) {
                    Object sortedItem = orderItemMap.get('OrderItem');
                    orderItemMap = (Map<String, Object>) sortedItem;
                } else {
                    throw new InboundException('Requisição sem produtos!');
                }
                
                Object externalIdValue = orderItemMap.get('ExternalId__c');
                Object quantityValue = orderItemMap.get('Quantity');
                
                Decimal itemQuantity = (Decimal) quantityValue;
                
                String itemExternalId = String.valueOf(externalIdValue);
                
                List<OrderItem> orderItems = [
                    SELECT Product2Id, ListPrice
                    FROM OrderItem
                    WHERE ExternalId__c = :itemExternalId
                    LIMIT 1 
                ];

                if(orderItems.isEmpty()) throw new InboundException('Refêrencia de Produto não encontrada!');
                
                Order orderPricebook = [
                    SELECT Pricebook2Id
                    FROM Order
                    WHERE Id = :orderRecord.Id
                ];
                
                if(orderPricebook == null) throw new InboundException('Pedido sem Pricebook disponivel!');
                
                OrderItem sourceItem = orderItems[0];
                List<PricebookEntry> entries = [
                    SELECT Id
                    FROM PricebookEntry
                    WHERE Product2Id = :sourceItem.Product2Id
                    AND Pricebook2Id = :orderPricebook.Pricebook2Id
                    AND IsActive = true
                    LIMIT 1
                ];

                if(entries.isEmpty()) throw new InboundException('Sem PricebookEntrys disponiveis para esse produto/pedido!');
                
                OrderItem copiedItem = new OrderItem(
                    ExternalId__c = String.valueOf(orderRecord.ExternalId__c) + '-' + itemExternalId,
                    OrderId = orderRecord.Id,
                    PricebookEntryId = entries[0].Id,
                    Quantity = itemQuantity,
                    UnitPrice = sourceItem.ListPrice
                );
                
                orderItemsFinal.add(copiedItem);
            }
        }
        
        upsert orderItemsFinal ExternalId__c;
    }
    
    private class InboundException extends Exception {}
    
}