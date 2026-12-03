enum OrderFulfilment { dineIn, takeaway, delivery, roomService, selfService, pickup }
enum OrderPaymentMethod { cashOnDelivery, payAtCounter, payAtPickup, payAtReception, online }
extension OrderFulfilmentApi on OrderFulfilment { String get apiValue => switch(this){OrderFulfilment.dineIn=>'DINE_IN',OrderFulfilment.takeaway=>'TAKEAWAY',OrderFulfilment.delivery=>'DELIVERY',OrderFulfilment.roomService=>'ROOM_SERVICE',OrderFulfilment.selfService=>'SELF_SERVICE',OrderFulfilment.pickup=>'PICKUP'}; String get label=>switch(this){OrderFulfilment.dineIn=>'Dine-in',OrderFulfilment.takeaway=>'Takeaway',OrderFulfilment.delivery=>'Delivery',OrderFulfilment.roomService=>'Room service',OrderFulfilment.selfService=>'Self-service',OrderFulfilment.pickup=>'Pickup'}; }
extension OrderPaymentApi on OrderPaymentMethod { String get apiValue=>switch(this){OrderPaymentMethod.cashOnDelivery=>'CASH_ON_DELIVERY',OrderPaymentMethod.payAtCounter=>'PAY_AT_COUNTER',OrderPaymentMethod.payAtPickup=>'PAY_AT_PICKUP',OrderPaymentMethod.payAtReception=>'PAY_AT_RECEPTION',OrderPaymentMethod.online=>'ONLINE'}; String get label=>switch(this){OrderPaymentMethod.cashOnDelivery=>'Cash on delivery',OrderPaymentMethod.payAtCounter=>'Pay at counter',OrderPaymentMethod.payAtPickup=>'Pay at pickup',OrderPaymentMethod.payAtReception=>'Pay at reception',OrderPaymentMethod.online=>'Pay online'}; }
class OrderCartLine {
  const OrderCartLine({required this.id,required this.name,required this.unitPrice,required this.quantity, this.catalogId,this.serviceId,this.packageId,this.note,this.variantId,this.variantName});
  final String id,name; final double unitPrice; final int quantity;
  final String? catalogId,serviceId,packageId,note,variantId,variantName;
  double get total=>unitPrice*quantity;
  Map<String,dynamic> toRequest()=>{'catalogId':catalogId,'variantId':variantId,'serviceId':serviceId,'packageId':packageId,'quantity':quantity,'note':note};
}
class PlacedOrder { const PlacedOrder({required this.orderNumber,required this.status,required this.grandTotal,required this.raw}); final String orderNumber,status; final double grandTotal; final Map<String,dynamic> raw; factory PlacedOrder.fromJson(Map<String,dynamic> j)=>PlacedOrder(orderNumber:j['orderNumber']?.toString()??'',status:j['status']?.toString()??'PENDING',grandTotal:(j['grandTotal'] as num?)?.toDouble()??0,raw:j); }
