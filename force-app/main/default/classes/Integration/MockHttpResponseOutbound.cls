 @isTest 
public class MockHttpResponseOutbound implements HttpCalloutMock {
    private Boolean isSuccess;
    private String bodySuccess;
    private String bodyError;
    private Integer statusCode;
    
    public MockHttpResponseOutbound() {}

    public MockHttpResponseOutbound(Boolean isSuccess, String bodySuccess, String bodyError) {
        this.isSuccess = isSuccess;
        this.bodySuccess = bodySuccess;
        this.bodyError = bodyError;
        this.statusCode = isSuccess ? 200 : 500;
    }

    public HTTPResponse respond(HTTPRequest request) {
        HttpResponse response = new HttpResponse();
        Map<String, Object> requestMap = (Map<String, Object>) JSON.deserializeUntyped(request.getBody());
        List<Object> requestListObjects = (List<Object>) requestMap.get('orderRequestList');
        
        if (requestListObjects == null || requestListObjects.isEmpty()) {
            this.isSuccess = false;
        } else {
            List<String> requiredFields = new List<String>{
                'externalId',
                'status',
                'accountId',
                'customer__c',
                'pricebook2Id',
                'addressId',
                'distributionCenterId',
                'paymentConditionId',
                'shippingMethod',
                'freightType',
                'effectiveDate',
                'deliveryDate',
                'orderItemList'
            };

            for (Object reqObj : requestListObjects) {
                Map<String, Object> orderMap = (Map<String, Object>) reqObj;

                for (String key : requiredFields) {
                    if (!orderMap.containsKey(key) || orderMap.get(key) == null) {
                        this.isSuccess = false;
                        break;
                    }
                }

                if (!this.isSuccess) break;

                String status = (String) orderMap.get('status');
                if (status != 'Draft') this.isSuccess = false;

                Map<String, Object> accountId = (Map<String, Object>) orderMap.get('accountId');
                if (accountId == null || !accountId.containsKey('externalId__c')) this.isSuccess = false;

                Map<String, Object> price = (Map<String, Object>) orderMap.get('pricebook2Id');
                if (price == null || !price.containsKey('externalId__c')) this.isSuccess = false;

                Map<String, Object> address = (Map<String, Object>) orderMap.get('addressId');
                if (address == null || !address.containsKey('externalId__c')) this.isSuccess = false;

                Map<String, Object> distributionCenter = (Map<String, Object>) orderMap.get('distributionCenterId');
                if (distributionCenter == null || !distributionCenter.containsKey('externalId__c')) this.isSuccess = false;

                List<Object> orderItemsList = (List<Object>) orderMap.remove('orderItemList');
                if (orderItemsList != null) {
                    for (Object objectMap : orderItemsList) {
                        Map<String, Object> orderItem = (Map<String, Object>) objectMap;
                        String s = (String) orderItem.get('externalId__c');
                        if (String.isBlank(s)) this.isSuccess = false;
                    }
                }
            }
        }

        this.statusCode = this.isSuccess ? 200 : 500;

        if (this.isSuccess) {
            response.setStatusCode(this.statusCode);
            response.setStatus('OK');
            response.setBody(this.bodySuccess == null ? '' : this.bodySuccess);
        } else {
            response.setStatusCode(this.statusCode);
            response.setStatus('Internal Server Error');
            response.setBody(this.bodyError == null ? '' : this.bodyError);
        }

        response.setHeader('Content-Type', 'application/json');
        return response;
    }
}
