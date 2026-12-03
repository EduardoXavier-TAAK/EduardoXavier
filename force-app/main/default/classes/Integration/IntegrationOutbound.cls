public with sharing class IntegrationOutbound {
    
    @Future(callout=true)
    public static void orderOutbound(Id id){
        Boolean hasAnyErrors = false;
        String errorMessage = '';
        List<String> externalIdList = new List<String>();
        Order order = new Order();
        
        String payloadIn = '';
        String payloadOut = '';
        
        Http http = new Http();
        HttpRequest request = new HttpRequest();
        HttpResponse response = new HttpResponse();
        
        String URI = '/services/apexrest/upsertOrder';
        
        try {
            order = [
            SELECT 
                    OrderNumber,
                    AccountId,
                    Account.Name,
                    Account.ExternalId__c, 
                    Account.CNPJ__c,
                    Account.Distribution_Center__r.Name,
                    Account.Distribution_Center__r.Code__c,
                    Account.Distribution_Center__r.ExternalId__c,
                    Account_Address__c,
                    Account_Address__r.ExternalId__c,
                    Account_Address__r.Name,
                    Account_Address__r.Public_Space__c,
                    Account_Address__r.Postal_Code__c,
                    Account_Address__r.District__c,
                    Payment_Condition__c,
                    Payment_Condition__r.ExternalId__c,
                    Pricebook2Id,
                    Pricebook2.ExternalId__c,
                    Pricebook2.Name,
                    Shipping_Type__c,
                    EffectiveDate,
                    Delivery_Date__c,
                    Description,
                    ExternalId__c,
                    Status,
                    (SELECT
                    ExternalId__c,
                    Quantity,
                    ListPrice,
                    PricebookEntry.ExternalId__c,
                    PricebookEntry.Product2.ExternalId__c
                    FROM OrderItems)
                FROM Order
                WHERE Id =: id].get(0);
            
            if (order.ExternalId__c != null) externalIdList.add(String.valueOf(order.ExternalId__c));
            
            List<Object> orderItemsPayload = new List<Object>();

            request.setEndpoint('callout:eduardo_credentials' + URI);
            request.setMethod('POST');
            request.setHeader('Content-Type', 'application/json');
            
            for (OrderItem orderItem : order.OrderItems) {
                orderItemsPayload.add(new Map<String, Object>{
                    'externalId' => orderItem.ExternalId__c,
                    'productExternalId' => orderItem.PricebookEntry.Product2.ExternalId__c,
                    'pricebookEntryExternalId' => orderItem.PricebookEntry.ExternalId__c,
                    'quantity' => orderItem.Quantity,
                    'unitPrice' => orderItem.ListPrice
                });
            }

            String cnpj = order.Account.CNPJ__c == null ? '' : order.Account.CNPJ__c.replaceAll('[^0-9]', '');
            
            Map<String, Object> orderPayload = new Map<String, Object>{
                'externalId' => order.ExternalId__c,
                'status' => 'Draft',
                'accountId' => new Map<String, Object>{
                    'name' => order.Account.Name,
                    'CNPJ__c' => cnpj,
                    'externalId__c' => order.Account.ExternalId__c
                },
                'customer__c' => order.Account.ExternalId__c,
                'pricebook2Id' =>  new Map<String, Object>{
                    'name' => order.Pricebook2.Name,
                    'externalId__c' => order.Pricebook2.ExternalId__c
                },
                'addressId' => new Map<String, Object>{
                    'name' => order.Account_Address__r.Name,
                    'accountId' => order.Account.ExternalId__c,
                    'publicSpace' => order.Account_Address__r.Public_Space__c,
                    'postalCode' => order.Account_Address__r.Postal_Code__c,
                    'district' => order.Account_Address__r.District__c,
                    'externalId__c' => order.Account_Address__r.ExternalId__c
                },
                'distributionCenterId' => new Map<String,Object>{
                    'name' => order.Account.Distribution_Center__r.Name,
                    'code' => order.Account.Distribution_Center__r.Code__c,
                    'externalId__c' => order.Account.Distribution_Center__r.ExternalId__c
                },
                'paymentConditionId' => order.Payment_Condition__r.ExternalId__c,
                'shippingMethod' => order.Shipping_Type__c,
                'freightType' => order.Shipping_Type__c,
                'effectiveDate' => order.EffectiveDate,
                'deliveryData' => order.Delivery_Date__c,
                'deliveryDate' => order.Delivery_Date__c,
                'orderItemList' => orderItemsPayload
            };
            
            Map<String, Object> requestWrapper = new Map<String, Object>{
                'orderRequestList' => new List<Object>{orderPayload}
            };
            
            request.setBody(JSON.serialize(requestWrapper));
            
            response = http.send(request);

            if (response.getStatusCode() != 200 && response.getStatusCode() != 201) {
                hasAnyErrors = true;
                errorMessage = response.getBody();
            }

            payloadOut = request.getBody();
            payloadIn = response.toString() + response.getBody();
            
        } catch (Exception e) {
            hasAnyErrors = true;
            errorMessage = e.getMessage();
            System.debug('Erro ao enviar o pedido: ' + e.getMessage());
        }

        payloadIn += errorMessage;
        
        if (order.Id != null) {
            List<IntegrationLog__c> relatedLogs = [
                SELECT Id
                FROM IntegrationLog__c
                WHERE Order__c = :order.Id
                AND Name LIKE '%Outbound'
                ORDER BY CreatedDate DESC
                LIMIT 2
            ];
            
            if (relatedLogs.size() > 1) delete relatedLogs[0];
            
        }
        
        IntegrationLog.createLog(
            'Order ' + ' - ' + System.now().format('yyyy-MM-dd HH:mm:ss'),
            externalIdList,
            'Outbound',
            payloadIn,
            payloadOut,
            errorMessage,
            URI,
            response.getStatusCode(),
            hasAnyErrors,
            false,
            order.Id
        );
        
    }
    
}