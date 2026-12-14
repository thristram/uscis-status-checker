'use strict';
// One web preview adapter for native Toggle / Switch semantics.
// Production: SwiftUI Toggle on iOS; Material 3 Switch on Android.
function switchMarkup({id,name,label,checked=false,disabled=false}){
 return '<input class="native-switch" type="checkbox" role="switch" switch '+(id?'id="'+esc(id)+'" ':'')+(name?'name="'+esc(name)+'" ':'')+'aria-label="'+esc(label)+'" '+(checked?'checked ':'')+(disabled?'disabled':'')+'>';
}
