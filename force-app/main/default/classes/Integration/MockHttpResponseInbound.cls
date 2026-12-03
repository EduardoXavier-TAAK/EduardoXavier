@isTest
public class MockHttpResponseInbound implements HttpCalloutMock {
  private Boolean isSuccess;
  private String bodySuccess;
  private String bodyError;
  private Integer statusCode;
  
  public MockHttpResponseInbound() {}
  
  public MockHttpResponseInbound(Boolean isSuccess, String bodySuccess, String bodyError) {
    this.isSuccess = isSuccess;
    this.bodySuccess = bodySuccess;
    this.bodyError = bodyError;
    this.statusCode = isSuccess ? 200 : 500;
  }
  
  
  public HTTPResponse respond(HTTPRequest request) {
    HttpResponse response = new HttpResponse();
    
    String status = '';
    this.isSuccess = true;
    this.statusCode = 200;
    this.bodySuccess = this.statusCode + ' OK';
    this.bodyError = '';
    
    Map<String, Object> requestBodyMap = (Map<String, Object>) JSON.deserializeUntyped(request.getBody());
    Object orderItemsValue = requestBodyMap.get('OrderItems');
    if (orderItemsValue instanceof String) {
      orderItemsValue = JSON.deserializeUntyped((String) orderItemsValue);
    }

    List<Object> orderItemsMap = new List<Object>();
    if (orderItemsValue instanceof List<Object>) {
      orderItemsMap = (List<Object>) orderItemsValue;
    } else if (orderItemsValue != null) {
      this.isSuccess = false;
      this.statusCode = 400;
      status = 'Bad Request';
      this.bodyError += 'Field OrderItems must be a list.';
    }

    List<String> requiredOrderFields = new List<String>{
      'Name',
      'Account',
      'Status',
      'Customer__r',
      'Account_Address__r',
      'Payment_Condition__r',
      'EffectiveDate',
      'Pricebook2',
      'ExternalId__c',
      'Shipping_Type__c',
      'OrderItems'
    };
    
    for (Object orderItemObj : orderItemsMap) {
      Map<String, Object> generalMap = (Map<String, Object>) orderItemObj;
      
      Map<String, Object> orderItemMap = (Map<String, Object>) generalMap.get('OrderItem');
      
      Boolean hasExternalId = orderItemMap.containsKey('ExternalId__c') || orderItemMap.containsKey('externalId');
      Object externalIdValue = orderItemMap.containsKey('ExternalId__c')
        ? orderItemMap.get('ExternalId__c')
        : orderItemMap.get('externalId');
      if (hasExternalId) {
        String externalId = externalIdValue == null ? null : String.valueOf(externalIdValue);
        if (externalId == null || String.isEmpty(externalId.trim())) {
          this.isSuccess = false;
          this.statusCode = 400;
          status = 'Bad Request';
          this.bodyError += 'OrderItem externalId is required.';
        }
      } else {
        this.isSuccess = false;
        this.statusCode = 400;
        status = 'Bad Request';
        this.bodyError += 'OrderItem externalId is missing.';
      }
      
      if(orderItemMap.containsKey('Quantity')) {
        Decimal quantity = (Decimal) orderItemMap.get('Quantity');
        
        if (quantity == null || quantity <= 0) {
          this.isSuccess = false;
          this.statusCode = 400;
          status = 'Bad Request';
          this.bodyError += 'OrderItem Quantity is required.';
        }
      } else {
        this.isSuccess = false;
        this.statusCode = 400;
        status = 'Bad Request';
        this.bodyError += 'OrderItem Quantity is missing.';
      }
      
      if(orderItemMap.containsKey('UnitPrice')) {
        Decimal unitPrice = (Decimal) orderItemMap.get('UnitPrice');
        
        if (unitPrice == null || unitPrice <= 0) {
          this.isSuccess = false;
          this.statusCode = 400;
          status = 'Bad Request';
          this.bodyError += 'OrderItem UnitPrice is required.';
          return response;
        }
      } else {
        this.isSuccess = false;
        this.statusCode = 400;
        status = 'Bad Request';
        this.bodyError += 'OrderItem UnitPrice is missing.';
      }
      
      
    }
    
    for(String key : requiredOrderFields) {
      if(requestBodyMap.get(key) == null) {
        this.isSuccess = false;
        this.statusCode = 400;
        status = 'Bad Request';
        this.bodyError += 'Field ' + key + ' is required.';
      }
    }
    
    
    if (this.isSuccess) {
      response.setStatusCode(this.statusCode);
      response.setStatus('OK');
      response.setBody(this.bodySuccess == null ? '' : this.bodySuccess);
    } else {
      response.setStatusCode(this.statusCode);
      response.setStatus(status);
      response.setBody(this.bodyError == null ? '' : this.bodyError);
    }
    
    response.setHeader('Content-Type', 'application/json');
    return response;
  }
}